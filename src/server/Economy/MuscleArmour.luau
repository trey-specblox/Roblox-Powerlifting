--!strict
--[[
	MuscleArmour
	Server / Economy

	Turns a fitted piece of gear into ARMOUR in that piece's shape (the Golden King set, References/Sun Wukong Study.md; the
	user picked "2, king armour" on 2026-12-25). MuscleCrust does loose rock, MuscleLaps layers of cloth; this does metal:

	  * PLATES of crimson lacquer over the chest, belly, back and thighs, the kneecap and the wrist. Each is an area of the
	    garment's own surface, cut out along an exact line and raised, so it bends with the body and fits every size.
	  * SCALES of gold on all the rest, in rows, each lapping over the next like roof tiles. A scale is ONE STIFF PIECE that
	    rides on the spot it is rooted in: when the cloth stretches the scales slide apart, nothing is ever pulled long (the
	    user turned the flame gear down for that: "its just stretched out flames").
	  * A thick gold TRIM round every plate and every edge of the garment, gold CLOUD CURLS, and JADE stones in gold rings.

	The fit is not changed: everything stands on the outside of the cloth, which stays under it in dark bronze.
	PERFORMANCE: made once per body and piece, then copied (MuscleWear), as every skinned piece.
]]

local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))
local MuscleLaps = require(script.Parent:WaitForChild("MuscleLaps"))

local MuscleArmour = {}

export type Look = {
	kind: string, -- "Singlet", "Knee" or "Wrist": which plates it has
	scale: { wide: number, long: number, row: number, high: number }, -- one scale, and how far apart its rows are (studs)
	plate: number, -- how far a plate stands off the cloth
	trim: number, -- half the width of the gold trim
	rim: number, -- the same, round the garment's own edges
	turns: number,
}
type Frame = { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }
-- A corner of the outer surface: its place, its way out, its joints, and the same place as x (to the wearer's outside), y
-- (down) and z (to the front); `rim` = studs to the garment's nearest edge.
type Spot = { p: Vector3, n: Vector3, ride: { number }?, x: number, y: number, z: number, nz: number, up: number, rim: number, id: number }
type Path = { Spot }

local blend = MuscleLaps.blend

-- The smaller of the two, the corner between them rounded over `k`.
local function smin(a: number, b: number, k: number): number
	local h = math.max(k - math.abs(a - b), 0) / k
	return math.min(a, b) - h * h * k * 0.25
end
local function all(k: number, ...: number): number
	local list = { ... }
	local out = list[1]
	for i = 2, #list do
		out = smin(out, list[i], k)
	end
	return out
end

-- The new piece, and what each triangle reads from the picture (as MuscleCrust.build). `under`: the heights (world y, low and
-- high) a belt covers.
function MuscleArmour.build(piece: MuscleGear.Piece, look: Look, frame: Frame, under: { number }?, joints: { string }?): (MuscleGear.Piece, { { any } })
	local count = #piece.points // 3
	local raw = table.create(count, Vector3.zero)
	for i = 1, count do
		raw[i] = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
	end
	local at, down, front, outer = frame.at, frame.down, frame.front, frame.outer
	local top, bottom = math.huge, -math.huge
	for _, p in ipairs(raw) do
		local y = (p - at):Dot(down)
		top, bottom = math.min(top, y), math.max(bottom, y)
	end

	-- ONE SPOT for all the points in one place
	local spots: { Spot } = {}
	local spotOf = table.create(count, 0)
	do
		local seen: { [string]: number } = {}
		for i, p in ipairs(raw) do
			local key = string.format("%d,%d,%d", math.round(p.X * 500), math.round(p.Y * 500), math.round(p.Z * 500))
			local id = seen[key]
			if id == nil then
				local d = p - at
				id = #spots + 1
				spots[id] = { p = p, n = Vector3.zero, ride = if piece.follow then piece.follow[i] else nil, x = d:Dot(outer), y = d:Dot(down), z = d:Dot(front),
					nz = 0, up = 0, rim = 9, id = id }
				seen[key] = id
			end
			spotOf[i] = id
		end
	end

	-- THE LEGS of a singlet: below the crotch each has its own middle line
	local singlet = look.kind == "Singlet"
	local crotch = bottom
	if singlet then
		local low = -math.huge
		for _, s in ipairs(spots) do
			if math.abs(s.x) < 0.07 then
				low = math.max(low, s.y)
			end
		end
		crotch = low
	end
	local legSum, legCount, legFront = 0, 0, 0
	for _, s in ipairs(spots) do
		if singlet and s.y > crotch + 0.05 then
			legSum += math.abs(s.x)
			legFront += s.z
			legCount += 1
		end
	end
	local legX, legZ = if legCount > 0 then legSum / legCount else 0, if legCount > 0 then legFront / legCount else 0

	-- THE OUTSIDE of the cloth: its faces that look away from the limb, with nothing of the piece lying right over them
	-- (`below`: a layer that lies under another and only shows when the hips bend)
	type Face = { a: number, b: number, c: number, n: Vector3, m: Vector3, out: boolean, lining: boolean, below: boolean }
	local faces: { Face } = {}
	local CELL = 0.3
	local cells: { [number]: { number } } = {}
	local function cellOf(p: Vector3): number
		return ((p.X // CELL) + 200) * 1000000 + ((p.Y // CELL) + 200) * 1000 + (p.Z // CELL) + 200
	end
	for f = 1, #piece.faces, 4 do
		local a, b, c = spotOf[piece.faces[f] + 1], spotOf[piece.faces[f + 1] + 1], spotOf[piece.faces[f + 2] + 1]
		local pa, pb, pc = spots[a].p, spots[b].p, spots[c].p
		local cross = (pb - pa):Cross(pc - pa)
		if cross.Magnitude > 2e-7 then
			local m = (pa + pb + pc) / 3
			local d = m - at
			local y = d:Dot(down)
			if singlet and y > crotch then
				local x = d:Dot(outer)
				d -= outer * (math.sign(x) * legX) + front * legZ
			end
			-- (across the limb; above the middle of the chest up counts too, for the top of the shoulders)
			local away = d - down * math.max(if singlet then 0 else -math.huge, d:Dot(down))
			-- (a singlet has under-layers and leg tubes' insides at the hips only: higher up all of it is outside. Asked face by
			--  face there, slivers in one strap came out as holes, and its plate and trim broke round them)
			local high = singlet and y < crotch * 0.45
			local face: Face = { a = a, b = b, c = c, n = cross, m = m, out = high or cross:Dot(away) > 0, lining = not high and cross:Dot(away) <= 0, below = false }
			table.insert(faces, face)
			local lo, hi = pa:Min(pb):Min(pc), pa:Max(pb):Max(pc)
			for x = lo.X // CELL, hi.X // CELL do
				for yy = lo.Y // CELL, hi.Y // CELL do
					for z = lo.Z // CELL, hi.Z // CELL do
						local key = (x + 200) * 1000000 + (yy + 200) * 1000 + z + 200
						local list = cells[key]
						if list == nil then
							list = {}
							cells[key] = list
						end
						table.insert(list, #faces)
					end
				end
			end
		end
	end
	for i, face in ipairs(faces) do
		if face.out and not (singlet and (face.m - at):Dot(down) < crotch * 0.45) then
			local n = face.n.Unit
			local first, same = math.huge, false
			local tried: { [number]: boolean } = { [i] = true }
			for step = 0, 5 do
				for _, j in ipairs(cells[cellOf(face.m + n * (step * 0.13))] or {}) do
					if not tried[j] then
						tried[j] = true
						local other = faces[j]
						local o, e1, e2 = spots[other.a].p, spots[other.b].p - spots[other.a].p, spots[other.c].p - spots[other.a].p
						local h = n:Cross(e2)
						local det = e1:Dot(h)
						if math.abs(det) > 1e-9 then
							local from = face.m - o
							local u = from:Dot(h) / det
							local q = from:Cross(e1)
							local v, far = n:Dot(q) / det, e2:Dot(q) / det
							if u >= 0 and v >= 0 and u + v <= 1 and far > 0.008 and far < first then
								first, same = far, other.n:Dot(n) > 0
							end
						end
					end
				end
			end
			if first < math.huge and same then
				face.out, face.below = false, true
			end
		end
	end

	-- THE EDGES of the garment: where its outside ends. Chained into loops; short ones are only flecks in the test above.
	local function chain(links: { { number } }): { { number } }
		local next_: { [number]: { number } } = {}
		for _, link in ipairs(links) do
			for k = 1, 2 do
				next_[link[k]] = next_[link[k]] or {}
				table.insert(next_[link[k]], link[3 - k])
			end
		end
		local used: { [string]: boolean } = {}
		local function key(a: number, b: number): string
			return if a < b then a .. "|" .. b else b .. "|" .. a
		end
		local loops: { { number } } = {}
		local function walk(start: number)
			local loop = { start }
			local here = start
			while true do
				local onward: number? = nil
				for _, n in ipairs(next_[here]) do
					if not used[key(here, n)] then
						onward = n
						break
					end
				end
				if onward == nil then
					break
				end
				used[key(here, onward)] = true
				table.insert(loop, onward)
				here = onward
				if here == start then
					break
				end
			end
			if #loop > 2 then
				table.insert(loops, loop)
			end
		end
		-- (open ends first, or a line would be cut in two)
		for _, link in ipairs(links) do
			for k = 1, 2 do
				if #next_[link[k]] == 1 then
					walk(link[k])
				end
			end
		end
		for _, link in ipairs(links) do
			if not used[key(link[1], link[2])] then
				walk(link[1])
			end
		end
		return loops
	end
	local rims: { Path } = {}
	do
		local sides: { [string]: { number } } = {}
		local order: { string } = {}
		for _, face in ipairs(faces) do
			if face.out then
				for _, side in ipairs({ { face.a, face.b }, { face.b, face.c }, { face.c, face.a } }) do
					local key = if side[1] < side[2] then side[1] .. "|" .. side[2] else side[2] .. "|" .. side[1]
					if sides[key] then
						sides[key][3] += 1
					else
						sides[key] = { side[1], side[2], 1 }
						table.insert(order, key)
					end
				end
				for _, id in ipairs({ face.a, face.b, face.c }) do
					spots[id].n += face.n
				end
			end
		end
		for _, s in ipairs(spots) do
			s.n = if s.n.Magnitude > 1e-9 then s.n.Unit else Vector3.zero
			s.nz, s.up = s.n:Dot(front), -s.n:Dot(down)
		end
		local links = {}
		for _, key in ipairs(order) do
			if sides[key][3] == 1 then
				table.insert(links, sides[key])
			end
		end
		for _, loop in ipairs(chain(links)) do
			local long = 0
			local path: Path = {}
			for k, id in ipairs(loop) do
				path[k] = spots[id]
				if k > 1 then
					long += (path[k].p - path[k - 1].p).Magnitude
				end
			end
			-- (nor the line at the crotch where one leg's cloth goes in behind the other's: no edge of the garment is there)
			local height, side = 0, 0
			for _, s in ipairs(path) do
				height += s.y / #path
				side += math.abs(s.x) / #path
			end
			if long > (if look.kind == "Wrist" then 1.0 else 1.6) and not (singlet and height > crotch * 0.6 and side < legX * 0.7) then
				table.insert(rims, path)
			end
		end
	end
	-- every spot's distance to the nearest edge
	local REACH = 0.5
	local rimOf: (Vector3) -> number
	do
		local near: { [number]: { Vector3 } } = {}
		local function cell(p: Vector3): number
			return ((p.X // REACH) + 200) * 1000000 + ((p.Y // REACH) + 200) * 1000 + (p.Z // REACH) + 200
		end
		for _, path in ipairs(rims) do
			for k = 2, #path do
				local a, b = path[k - 1].p, path[k].p
				local steps = math.max(1, math.ceil((b - a).Magnitude / 0.06))
				for t = 1, steps do
					local p = a:Lerp(b, t / steps)
					local key = cell(p)
					near[key] = near[key] or {}
					table.insert(near[key], p)
				end
			end
		end
		rimOf = function(p: Vector3): number
			local best = REACH
			for x = -1, 1 do
				for y = -1, 1 do
					for z = -1, 1 do
						for _, q in ipairs(near[cell(p + Vector3.new(x, y, z) * REACH)] or {}) do
							best = math.min(best, (q - p).Magnitude)
						end
					end
				end
			end
			return best
		end
		for _, s in ipairs(spots) do
			s.rim = rimOf(s.p)
		end
	end

	-- FEWER FACES: the fitted cloth is finer than armour needs. A spot is taken out (its faces drawn to a neighbour) where the
	-- cloth is as good as flat round it, both spots follow the same joints alike, and no edge of the garment is near.
	do
		local FLAT, LONGEST = 0.007, if singlet then 0.24 else 0.17
		local round_: { { number } } = table.create(#spots)
		for i = 1, #spots do
			round_[i] = {}
		end
		for i, face in ipairs(faces) do
			for _, id in ipairs({ face.a, face.b, face.c }) do
				table.insert(round_[id], i)
			end
		end
		local function alike(a: { number }?, b: { number }?): boolean
			if a == b or a == nil or b == nil then
				return a == b
			end
			if #a ~= #b then
				return false
			end
			for k = 1, #a, 2 do
				if a[k] ~= b[k] or math.abs(a[k + 1] - b[k + 1]) > 0.05 then
					return false
				end
			end
			return true
		end
		local gone: { [number]: boolean } = {}
		for _ = 1, 3 do
			local resting: { [number]: boolean } = {}
			for i, s in ipairs(spots) do
				local mine = round_[i]
				-- (nor on the middle line: the gold between the plates runs down it)
				if not resting[i] and s.rim > 0.05 and #mine > 2 and not (singlet and math.abs(s.x) < 0.16) then
					-- (all its faces one layer, and closed round it)
					local times: { [number]: number } = {}
					local whole = true
					for _, f in ipairs(mine) do
						local face = faces[f]
						whole = whole and face.out == faces[mine[1]].out and face.below == faces[mine[1]].below
						for _, id in ipairs({ face.a, face.b, face.c }) do
							if id ~= i then
								times[id] = (times[id] or 0) + 1
							end
						end
					end
					for _, n in pairs(times) do
						whole = whole and n == 2
					end
					if whole then
						local best, bestOff = nil :: number?, FLAT
						for _, f in ipairs(mine) do
							local face = faces[f]
							for _, id in ipairs({ face.a, face.b, face.c }) do
								local to = spots[id]
								if id ~= i and times[id] == 2 and (to.p - s.p).Magnitude < LONGEST and alike(s.ride, to.ride) then
									local off = 0
									for _, g in ipairs(mine) do
										local other = faces[g]
										if other.a ~= id and other.b ~= id and other.c ~= id then
											local a = if other.a == i then to.p else spots[other.a].p
											local b = if other.b == i then to.p else spots[other.b].p
											local c = if other.c == i then to.p else spots[other.c].p
											local cross = (b - a):Cross(c - a)
											local long = math.max((b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude)
											-- (no turned face, no sliver, none longer than a scale)
											if cross.Magnitude < long * long * 0.18 or cross.Unit:Dot(other.n.Unit) < 0.94 or long > LONGEST * 1.35 then
												off = math.huge
												break
											end
											off = math.max(off, math.abs((s.p - a):Dot(cross.Unit)))
										end
									end
									if off < bestOff then
										best, bestOff = id, off
									end
								end
							end
						end
						if best then
							for id in pairs(times) do
								resting[id] = true
							end
							for _, f in ipairs(mine) do
								local face = faces[f]
								if face.a == best or face.b == best or face.c == best then
									gone[f] = true
								else
									face.a = if face.a == i then best else face.a
									face.b = if face.b == i then best else face.b
									face.c = if face.c == i then best else face.c
									local a, b, c = spots[face.a].p, spots[face.b].p, spots[face.c].p
									face.n, face.m = (b - a):Cross(c - a), (a + b + c) / 3
									table.insert(round_[best], f)
								end
							end
							round_[i] = {}
							for id in pairs(times) do
								local kept = {}
								for _, f in ipairs(round_[id]) do
									if not gone[f] then
										table.insert(kept, f)
									end
								end
								round_[id] = kept
							end
						end
					end
				end
			end
		end
		local kept: { Face } = {}
		for i, face in ipairs(faces) do
			if not gone[i] then
				table.insert(kept, face)
			end
		end
		faces = kept
	end

	-- Between two spots.
	local function between(a: Spot, b: Spot, t: number): Spot
		return { p = a.p:Lerp(b.p, t), n = a.n:Lerp(b.n, t), ride = blend(a.ride, b.ride, t), x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t,
			z = a.z + (b.z - a.z) * t, nz = a.nz + (b.nz - a.nz) * t, up = a.up + (b.up - a.up) * t, rim = a.rim + (b.rim - a.rim) * t, id = 0 }
	end

	-- WHERE THE PLATES ARE: a number for every spot, studs inside the plate's outline (below 0 = outside it).
	type Plate = { field: (Spot) -> number }
	local plates: { Plate } = {}
	local curls: { { x: number, y: number, size: number, turn: number, way: number, face: number } } = {} -- (face 1 = front, -1 = back, 0 = the wrist's outside)
	local stones: { { x: number, y: number, size: number, face: number } } = {}
	local GAP = look.trim + 0.012
	local EDGE = look.rim + look.trim + 0.004
	-- (which way a sleeve's plate looks: straight ahead on a knee; a wrist's, forward and out)
	local ahead = if look.kind == "Wrist" then (front * 0.75 + outer * 0.66).Unit else front
	local across = if look.kind == "Wrist" then ahead:Cross(down).Unit else outer
	local function flat(s: Spot): (number, number)
		return (s.p - at):Dot(across), s.n:Dot(ahead)
	end
	if singlet then
		-- measured on this body: how low the neck comes in front and behind, the armholes' lowest point, the belt, the legs' ends
		local neck, nape, arm, hem = top, top, top, bottom
		for _, path in ipairs(rims) do
			local low, middle, side = -math.huge, false, 0
			for _, s in ipairs(path) do
				low = math.max(low, s.y)
				middle = middle or math.abs(s.x) < 0.09
				side += math.sign(s.x)
			end
			if low < 0.6 and middle then
				for _, s in ipairs(path) do
					if math.abs(s.x) < 0.12 then
						if s.z > 0 then
							neck = math.max(neck, s.y)
						else
							nape = math.max(nape, s.y)
						end
					end
				end
			elseif low < 0.9 and math.abs(side) > #path * 0.8 then
				arm = math.max(arm, low)
			elseif low > crotch then
				hem = math.min(hem, low)
			end
		end
		local belt0, belt1 = crotch * 0.36, crotch * 0.62
		if under then
			belt0, belt1 = at.Y - under[2], at.Y - under[1]
		end
		-- (half as wide as the front is at the belt)
		local half = 0
		for _, s in ipairs(spots) do
			if math.abs(s.y - belt0) < 0.2 then
				half = math.max(half, math.abs(s.x))
			end
		end
		-- (the straps' highest line: the chest's plates come up to it from the front, the back's from behind)
		local ridge, ridgeCount = 0, 0
		for _, s in ipairs(spots) do
			if s.y < top + 0.05 then
				ridge += s.z
				ridgeCount += 1
			end
		end
		ridge /= math.max(1, ridgeCount)
		local chestLow = math.min(arm + 0.26, belt0 - 0.52)
		local function chest(s: Spot): number
			local x = math.abs(s.x)
			local low = chestLow + 0.05 - 0.8 * math.max(0, x - half * 0.42) ^ 2
			return all(0.09, s.rim - EDGE, x - GAP, low - s.y, (math.max(s.nz, s.up) - 0.30) * 0.55, s.z - ridge - GAP)
		end
		table.insert(plates, { field = chest })
		-- the belly: two rows of two
		local from, to = chestLow + 0.05 + GAP * 2, belt0 - 0.03
		local wide = half * 0.50
		local rows = if to - from > 0.62 then 2 else 1
		local tall = (to - from) / rows
		for row = 1, rows do
			local y0, y1 = from + (row - 1) * tall + (if row > 1 then GAP else 0), from + row * tall - (if row < rows then GAP else 0)
			table.insert(plates, { field = function(s)
				local x = math.abs(s.x)
				-- (the top row follows the chest's lower line)
				return all(0.10, x - GAP, wide - x - 0.10 * (s.y - y0), s.y - y0, y1 - s.y, (s.nz - 0.2) * 0.6)
			end })
		end
		-- below the belt: a shield, coming to a point
		local point_ = belt1 + (crotch - belt1) * 0.80
		table.insert(plates, { field = function(s)
			local t = math.clamp((s.y - belt1) / (point_ - belt1), 0, 1.4)
			return all(0.08, half * 0.46 * (1 - t ^ 1.7) - math.abs(s.x), s.y - belt1 - 0.05, (s.nz - 0.1) * 0.6)
		end })
		-- the thighs: from the hip down and out, ending above the hem
		table.insert(plates, { field = function(s)
			local x = math.abs(s.x) - legX
			local start = belt1 + 0.16 + math.max(0, 0.50 - (x + 0.30)) * 0.85
			return all(0.12, s.y - start, hem - 0.20 - 0.9 * x * x - s.y, x + 0.26, (s.nz - 0.12) * 0.6, s.rim - EDGE)
		end })
		-- the back: two shoulder blades, long toward the spine
		table.insert(plates, { field = function(s)
			local x = math.abs(s.x)
			return all(0.10, s.rim - EDGE, x - GAP, belt0 - 0.16 - 0.95 * x - s.y, (math.max(-s.nz, s.up) - 0.34) * 0.6, ridge - GAP - s.z)
		end })
		for _, side in ipairs({ 1, -1 }) do
			table.insert(curls, { x = side * half * 0.62, y = chestLow - 0.17, size = 0.150, turn = 0, way = side, face = 1 })
			table.insert(curls, { x = side * (legX + 0.12), y = hem - 0.34, size = 0.150, turn = 0, way = side, face = 1 })
			table.insert(curls, { x = side * half * 0.40, y = arm + 0.10, size = 0.160, turn = 0, way = side, face = -1 })
		end
		table.insert(stones, { x = 0, y = neck + 0.16, size = 0.085, face = 1 })
		table.insert(stones, { x = 0, y = nape + 0.20, size = 0.085, face = -1 })
	else
		local long = bottom - top
		local round_ = 0
		for _, s in ipairs(spots) do
			round_ = math.max(round_, math.abs((flat(s))))
		end
		local middle = (top + bottom) / 2
		local a, b = round_ * (if look.kind == "Knee" then 0.62 else 0.60), long * (if look.kind == "Knee" then 0.31 else 0.30)
		table.insert(plates, { field = function(s)
			local x, facing = flat(s)
			-- (a shield: round above, coming to a soft point below)
			local y = (s.y - middle) / b
			local w = a * (if y > 0 then 1 - 0.30 * y else 1)
			return math.min((1 - math.sqrt((x / w) ^ 2 + y * y)) * math.min(a, b), (facing - 0.1) * 0.6)
		end })
		table.insert(stones, { x = 0, y = middle, size = if look.kind == "Knee" then 0.105 else 0.072, face = 0 })
		local size = if look.kind == "Knee" then 0.105 else 0.066
		for _, side in ipairs({ 1, -1 }) do
			table.insert(curls, { x = side * a * 0.80, y = bottom - long * 0.17, size = size, turn = 0, way = side, face = 0 })
		end
	end

	-- WHAT IS BUILT
	local points: { number } = {}
	local follow: { { number } } = {}
	local out: { number } = {}
	local reads: { { any } } = {}
	local function point(p: Vector3, ride: { number }?): number
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		if piece.follow then
			table.insert(follow, ride or piece.follow[1])
		end
		return #points // 3 - 1
	end
	local function triangle(a: number, b: number, c: number, read: { any })
		table.insert(out, a)
		table.insert(out, b)
		table.insert(out, c)
		table.insert(out, 0)
		table.insert(reads, read)
	end

	-- every spot in every plate
	local inside: { { number } } = table.create(#plates)
	for k, plate in ipairs(plates) do
		local list = table.create(#spots, -1)
		for i, s in ipairs(spots) do
			list[i] = if s.n == Vector3.zero then -1 else plate.field(s)
		end
		inside[k] = list
	end

	-- THE CLOTH under it all, in dark bronze. (Left out: what lies under the middle of a plate, and the lining away from the
	-- edges, where nobody can look)
	do
		local ids: { [number]: number } = {}
		for _, face in ipairs(faces) do
			local hidden = false
			if face.lining then
				-- (a singlet's are the tops of its leg tubes too, which the hips uncover when they bend: those stay)
				hidden = not singlet and spots[face.a].rim > 0.1 and spots[face.b].rim > 0.1 and spots[face.c].rim > 0.1
			elseif face.out then
				for _, list in ipairs(inside) do
					hidden = hidden or (list[face.a] > 0.05 and list[face.b] > 0.05 and list[face.c] > 0.05)
				end
			end
			if not hidden then
				for _, id in ipairs({ face.a, face.b, face.c }) do
					ids[id] = ids[id] or point(spots[id].p, spots[id].ride)
				end
				triangle(ids[face.a], ids[face.b], ids[face.c], { "Band:Under", spots[face.a].x * 0.2, 0.5, spots[face.b].x * 0.2, 0.5, spots[face.c].x * 0.2, 0.5 })
			end
		end
	end

	-- A TRIM along a path: a low round bar of gold, `half` wide each way, standing on the surface `lift` up.
	local function trim(path: Path, closed: boolean, half: number, lift: number, taper: boolean?, fine: boolean?)
		-- (evened out, then one step every so often)
		local list = table.clone(path)
		if closed then
			table.remove(list)
		end
		for _ = 1, 3 do
			local last = list
			list = table.create(#last)
			for k, s in ipairs(last) do
				local before, after = last[k - 1], last[k + 1]
				if closed then
					before, after = before or last[#last], after or last[1]
				end
				if before and after then
					local m = table.clone(s)
					m.p = s.p * 0.5 + (before.p + after.p) * 0.25
					m.n = s.n * 0.5 + (before.n + after.n) * 0.25
					list[k] = m
				else
					list[k] = s
				end
			end
		end
		if closed then
			table.insert(list, list[1])
		end
		local total = 0
		for k = 2, #list do
			total += (list[k].p - list[k - 1].p).Magnitude
		end
		local step = if fine then half * 2.2 elseif taper then math.max(0.055, half * 1.7) else math.max(0.11, half * 3.6)
		local n = math.max(3, math.round(total / step))
		local even: Path = {}
		local gone, k = 0, 2
		for i = 0, n do
			local want = total * i / n
			while k < #list and gone + (list[k].p - list[k - 1].p).Magnitude < want do
				gone += (list[k].p - list[k - 1].p).Magnitude
				k += 1
			end
			local size = (list[k].p - list[k - 1].p).Magnitude
			table.insert(even, between(list[k - 1], list[k], if size > 1e-6 then math.clamp((want - gone) / size, 0, 1) else 0))
		end
		local SHAPE = { { -1, 0, 0.02 }, { 0, 0.95, 0.5 }, { 1, 0, 0.98 } }
		local rows: { { number } } = {}
		for i, s in ipairs(even) do
			if closed and i == #even then
				rows[i] = rows[1]
				break
			end
			local before = if i > 1 then even[i - 1] elseif closed then even[#even - 1] else s
			local after = if i < #even then even[i + 1] else s
			local along = after.p - before.p
			local up = if s.n.Magnitude > 1e-6 then s.n.Unit else front
			local side = along:Cross(up)
			side = if side.Magnitude > 1e-9 then side.Unit else outer
			local w = half
			if taper then
				w *= math.clamp(math.min(i - 0.4, #even - i + 0.6) / 3, 0.15, 1)
			end
			local row = {}
			for c, shape in ipairs(SHAPE) do
				row[c] = point(s.p + up * (lift + shape[2] * w * 1.05 - (if shape[2] == 0 then 0.03 else 0)) + side * (shape[1] * w), s.ride)
			end
			rows[i] = row
		end
		for i = 2, #rows do
			local a, b = rows[i - 1], rows[i]
			local x0, x1 = (i - 1) * 0.021, i * 0.021
			for c = 1, 2 do
				local y0, y1 = SHAPE[c][3], SHAPE[c + 1][3]
				triangle(a[c], a[c + 1], b[c + 1], { "Band:Gold", x0, y0, x0, y1, x1, y1 })
				triangle(a[c], b[c + 1], b[c], { "Band:Gold", x0, y0, x1, y1, x1, y0 })
			end
		end
	end

	-- THE PLATES. Every face is cut along
	-- the outline and along a second line inside it, where the bevel ends.
	local RISE = { { 0, 0.66 }, { 0.055, 1 } }
	for k, plate in ipairs(plates) do
		local list = inside[k]
		local field = plate.field
		type Corner = { s: Spot, f: number, key: string }
		local made: { [string]: number } = {}
		local corners: { [string]: Corner } = {}
		local function corner(id: number): Corner
			local key = tostring(id)
			local c = corners[key]
			if c == nil then
				c = { s = spots[id], f = list[id], key = key }
				corners[key] = c
			end
			return c
		end
		local function middle(a: Corner, b: Corner): Corner
			local key = if a.key < b.key then a.key .. "+" .. b.key else b.key .. "+" .. a.key
			local c = corners[key]
			if c == nil then
				local s = between(a.s, b.s, 0.5)
				-- (measured, not shared out: a strap can be one face wide, both its sides on an edge)
				s.rim = rimOf(s.p)
				c = { s = s, f = field(s), key = key }
				corners[key] = c
			end
			return c
		end
		local function cut(a: Corner, b: Corner, level: number): Corner
			-- (always from the same end, so both faces of an edge get the very same point)
			if a.key > b.key then
				a, b = b, a
			end
			local key = string.format("%s/%s@%.3f", a.key, b.key, level)
			local c = corners[key]
			if c == nil then
				c = { s = between(a.s, b.s, (level - a.f) / (b.f - a.f)), f = level, key = key }
				corners[key] = c
			end
			return c
		end
		local function heightAt(f: number): number
			for q = 2, #RISE do
				if f <= RISE[q][1] then
					local a, b = RISE[q - 1], RISE[q]
					return look.plate * (a[2] + (b[2] - a[2]) * (f - a[1]) / (b[1] - a[1]))
				end
			end
			return look.plate
		end
		local function idOf(c: Corner): number
			local id = made[c.key]
			if id == nil then
				id = point(c.s.p + c.s.n * heightAt(c.f), c.s.ride)
				made[c.key] = id
			end
			return id
		end
		-- the part of a polygon with the field above (or below) a level
		local function part(poly: { Corner }, level: number, above: boolean): { Corner }
			local kept: { Corner } = {}
			for i, a in ipairs(poly) do
				local b = poly[i % #poly + 1]
				local inA, inB = (a.f >= level) == above, (b.f >= level) == above
				if inA then
					table.insert(kept, a)
				end
				if inA ~= inB and math.abs(a.f - b.f) > 1e-9 then
					table.insert(kept, cut(a, b, level))
				end
			end
			return kept
		end
		local links: { { any } } = {}
		local laid: { { Corner } } = {}
		local function lay(poly: { Corner })
			for i = 2, #poly - 1 do
				local a, b, c = poly[1], poly[i], poly[i + 1]
				if a ~= b and b ~= c and a ~= c then
					table.insert(laid, { a, b, c })
				end
			end
		end
		local function face3(a: Corner, b: Corner, c: Corner)
			if a.f <= 0 and b.f <= 0 and c.f <= 0 then
				return
			end
			local poly = part({ a, b, c }, 0, true)
			for i, p in ipairs(poly) do
				local q = poly[i % #poly + 1]
				if p.f == 0 and q.f == 0 and p ~= q then
					table.insert(links, { p, q })
				end
			end
			for q = 2, #RISE do
				local low = part(poly, RISE[q][1], false)
				if #low > 2 then
					lay(low)
				end
				poly = part(poly, RISE[q][1], true)
				if #poly < 3 then
					return
				end
			end
			lay(poly)
		end
		-- (a long side near the outline is halved first, so the line runs clean. Asked side by side, not face by face: both
		--  faces of a side then agree, or a bent knee showed specks between them)
		local function halved(a: Corner, b: Corner): boolean
			return math.max(a.f, b.f) > -0.10 and math.min(a.f, b.f) < 0.12 and (a.s.p - b.s.p).Magnitude > 0.11
		end
		for _, face in ipairs(faces) do
			if face.out then
				local tri = { corner(face.a), corner(face.b), corner(face.c) }
				local mids: { [number]: Corner } = {}
				local number, last = 0, 0
				for q, a in ipairs(tri) do
					local b = tri[q % 3 + 1]
					if halved(a, b) then
						mids[q] = middle(a, b)
						number += 1
						last = q
					end
				end
				if number == 0 then
					face3(tri[1], tri[2], tri[3])
				elseif number == 3 then
					face3(tri[1], mids[1], mids[3])
					face3(mids[1], tri[2], mids[2])
					face3(mids[3], mids[2], tri[3])
					face3(mids[1], mids[2], mids[3])
				else
					-- (one or two: a fan from the last middle point)
					local poly: { Corner } = {}
					for q = 1, 3 do
						local k_ = (last - 1 + q) % 3 + 1
						table.insert(poly, tri[k_])
						if mids[k_] and k_ ~= last then
							table.insert(poly, mids[k_])
						end
					end
					for q = 1, #poly - 1 do
						face3(mids[last], poly[q], poly[q + 1])
					end
				end
			end
		end
		-- (a piece smaller than a stone is no plate: a narrow strap left such chips)
		local root: { [Corner]: Corner } = {}
		local function rootOf(c: Corner): Corner
			while root[c] and root[c] ~= c do
				c = root[c]
			end
			return c
		end
		for _, tri in ipairs(laid) do
			local first = rootOf(tri[1])
			for q = 2, 3 do
				local other = rootOf(tri[q])
				if other ~= first then
					root[other] = first
				end
			end
		end
		local area: { [Corner]: number } = {}
		for _, tri in ipairs(laid) do
			local a, b, c = tri[1], tri[2], tri[3]
			local r = rootOf(a)
			area[r] = (area[r] or 0) + (b.s.p - a.s.p):Cross(c.s.p - a.s.p).Magnitude / 2
		end
		for _, tri in ipairs(laid) do
			local a, b, c = tri[1], tri[2], tri[3]
			if area[rootOf(a)] > 0.05 then
				triangle(idOf(a), idOf(b), idOf(c), { "Band:Lacquer", a.s.x * 0.3, math.clamp(a.f / 0.34, 0.01, 0.99), b.s.x * 0.3, math.clamp(b.f / 0.34, 0.01, 0.99),
					c.s.x * 0.3, math.clamp(c.f / 0.34, 0.01, 0.99) })
			end
		end
		-- its gold trim, along the outline
		local ids: { [string]: number } = {}
		local line: Path = {}
		local pairs_: { { number } } = {}
		for _, link in ipairs(links) do
			if (area[rootOf(link[1])] or 0) <= 0.05 then
				continue
			end
			for i = 1, 2 do
				if ids[link[i].key] == nil then
					table.insert(line, link[i].s)
					ids[link[i].key] = #line
				end
			end
			table.insert(pairs_, { ids[link[1].key], ids[link[2].key] })
		end
		for _, loop in ipairs(chain(pairs_)) do
			local path: Path = {}
			local long = 0
			for i, id in ipairs(loop) do
				path[i] = line[id]
				if i > 1 then
					long += (path[i].p - path[i - 1].p).Magnitude
				end
			end
			if long > 0.4 then
				trim(path, loop[1] == loop[#loop], look.trim, look.plate * 0.55)
			end
		end
	end

	-- THE SCALES, row under row
	local function plated(s: Spot): number
		local best = -math.huge
		for _, plate in ipairs(plates) do
			best = math.max(best, plate.field(s))
		end
		return best
	end
	local WIDE, LONG, ROW, HIGH = look.scale.wide, look.scale.long, look.scale.row, look.scale.high
	-- (a shield: x in half widths, y in lengths, how high it stands)
	local SCALE = { { -0.94, -0.06, 0.10 }, { 0.94, -0.06, 0.10 }, { 1.0, 0.52, 0.62 }, { 0.62, 0.84, 0.86 }, { 0, 1.0, 1 }, { -0.62, 0.84, 0.86 }, { -1.0, 0.52, 0.62 } }
	local shade = Random.new(17)
	local function scale(s: Spot, along: Vector3, LONG: number, HIGH: number)
		local n = s.n.Unit
		along = (along - n * along:Dot(n)).Unit
		local on = along:Cross(n)
		if on:Dot(down) < 0 then
			on = -on
		end
		local right = n:Cross(on) -- (so its corners always run the same way round)
		local x = shade:NextNumber()
		local ring = {}
		for i, c in ipairs(SCALE) do
			ring[i] = point(s.p + right * (c[1] * WIDE * 0.5) + on * (c[2] * LONG) + n * (c[3] * HIGH + 0.010), s.ride)
		end
		local crown = point(s.p + on * (0.46 * LONG) + n * (HIGH * 0.95 + 0.012), s.ride)
		local flip = (right:Cross(on)):Dot(n) < 0
		for i = 2, #SCALE do
			local a, b = SCALE[i], SCALE[i % #SCALE + 1]
			local ia, ib = ring[i], ring[i % #SCALE + 1]
			local read = { "Band:Scale", x + 0.05, 0.62, x + a[1] * 0.05 + 0.05, 0.05 + 0.92 * math.max(0, a[2]), x + b[1] * 0.05 + 0.05, 0.05 + 0.92 * math.max(0, b[2]) }
			if flip then
				read = { read[1], read[2], read[3], read[6], read[7], read[4], read[5] }
				triangle(crown, ib, ia, read)
			else
				triangle(crown, ia, ib, read)
			end
		end
	end
	local rowAt = top + look.rim
	local odd = false
	-- (one row: the line where `value` is `level`, by default a height. `crease`: a row in the crease under the seat)
	local function row(level: number, odd: boolean, value: (Spot) -> number, crease: boolean)
		-- the line round the garment at this height
		local cutAt: { [string]: number } = {}
		local line: Path = {}
		local links: { { number } } = {}
		for _, face in ipairs(faces) do
			if face.out then
				local ends = {}
				for _, side in ipairs({ { face.a, face.b }, { face.b, face.c }, { face.c, face.a } }) do
					local i, j = math.min(side[1], side[2]), math.max(side[1], side[2])
					local a, b = spots[i], spots[j]
					local va, vb = value(a), value(b)
					if (va >= level) ~= (vb >= level) then
						local key = i .. "|" .. j
						if cutAt[key] == nil then
							table.insert(line, between(a, b, (level - va) / (vb - va)))
							cutAt[key] = #line
						end
						table.insert(ends, cutAt[key])
					end
				end
				if #ends == 2 then
					table.insert(links, ends)
				end
			end
		end
		for _, loop in ipairs(chain(links)) do
			local path: Path = {}
			local far = { 0 }
			for i, id in ipairs(loop) do
				path[i] = line[id]
				if i > 1 then
					far[i] = far[i - 1] + (path[i].p - path[i - 1].p).Magnitude
				end
			end
			local total = far[#far]
			local closed = loop[1] == loop[#loop]
			if total < WIDE * 0.7 then
				continue
			end
			-- (counted from the front's middle, or a leg's own, so left and right come out as each other's mirror)
			local start, best = 0, math.huge
			for i, s in ipairs(path) do
				local off = math.abs(s.x) - (if singlet and s.y > crotch then legX else 0)
				local score = math.abs(off) + (if s.nz > 0 then 0 else 3)
				if score < best then
					start, best = far[i], score
				end
			end
			local each = WIDE * 0.93
			local number = if closed then math.max(3, math.round(total / each)) else math.ceil(total / each) + 1
			if closed then
				each = total / number
			end
			for i = 0, number - 1 do
				local want = if closed then (start + (i + (if odd then 0.5 else 0)) * each) % total
					else start + (i - math.floor(start / each) + (if odd then 0.5 else 0)) * each
				if want < 0 or want > total then
					continue
				end
				local q = 2
				while q < #far and far[q] < want do
					q += 1
				end
				local a, b = path[q - 1], path[q]
				local size = far[q] - far[q - 1]
				local s = between(a, b, if size > 1e-6 then (want - far[q - 1]) / size else 0)
				local covered = under ~= nil and s.p.Y > under[1] - 0.02 and s.p.Y < under[2] - 0.06
				-- (one that looks straight up or down has no row to lie in)
				if s.n.Magnitude > 0.5 and math.abs(s.n.Unit:Dot(down)) < (if crease then 0.98 else 0.86) and s.rim > look.rim * 0.8 and not covered and plated(s) < 0.02
					and not (s.rim < LONG * 0.8 and plated(s) > -LONG * 0.25) then
					-- (one near the garment's lower edge is shorter: its tip ends at the gold)
					local long = LONG
					if s.y > (if singlet then crotch - 0.1 else (top + bottom) / 2) and not crease then
						long = math.min(LONG, s.rim - look.rim * 0.3)
					end
					local along = b.p - a.p
					if along.Magnitude > 1e-6 and long > LONG * 0.4 then
						-- (one whose tip reaches a plate lies flat, so it goes in under its edge)
						local n = s.n.Unit
						local on = down - n * down:Dot(n)
						on = if on.Magnitude > 1e-6 then on.Unit else down
						local tip = table.clone(s)
						tip.p += on * long
						tip.x += on:Dot(outer) * long
						tip.y += on:Dot(down) * long
						scale(s, along, long, if plated(tip) > -look.trim then HIGH * 0.3 elseif crease then HIGH * 0.6 else HIGH)
					end
				end
			end
		end
	end
	while rowAt < bottom - LONG * 0.4 do
		row(rowAt, odd, function(q)
			return q.y
		end, false)
		rowAt += ROW
		odd = not odd
	end

	-- THE CREASE UNDER THE SEAT: one narrow strip of cloth goes from the hips' joint to the leg's there, and opens many times as
	-- wide in a squat. So its rows are not a height apart but a share of that change apart: folded together when he stands,
	-- fanned out evenly when he squats.
	local hips = if singlet and joints then table.find(joints, "LowerTorso") else nil
	if hips then
		local function held(s: Spot): number
			if s.nz > 0.35 or s.y < crotch * 0.7 then
				return -1
			end
			local ride = s.ride
			if ride then
				for k = 1, #ride, 2 do
					if ride[k] == hips - 1 then
						return ride[k + 1]
					end
				end
			end
			return 0
		end
		for k = 1, 6 do
			row(1 - (k - 0.4) / 6.2, k % 2 == 0, held, true)
		end
	end

	-- THE GARMENT'S EDGES in gold
	for _, path in ipairs(rims) do
		trim(path, path[1] == path[#path], look.rim, 0.0)
	end

	-- A place on the outside seen from the front (1), the back (-1), or a sleeve's own way (0)
	local function find(x: number, y: number, side: number): Spot?
		local way = if side == -1 then -front else ahead
		local best: Spot? = nil
		local nearest = -math.huge
		for _, face in ipairs(faces) do
			if face.out and face.n:Dot(way) > 0 then
				local a, b, c = spots[face.a], spots[face.b], spots[face.c]
				if math.max(a.y, b.y, c.y) >= y and math.min(a.y, b.y, c.y) <= y then
					local ax, bx, cx = (a.p - at):Dot(across), (b.p - at):Dot(across), (c.p - at):Dot(across)
					local area = (bx - ax) * (c.y - a.y) - (cx - ax) * (b.y - a.y)
					if math.abs(area) > 1e-9 then
						local v = ((x - ax) * (c.y - a.y) - (cx - ax) * (y - a.y)) / area
						local w = ((bx - ax) * (y - a.y) - (x - ax) * (b.y - a.y)) / area
						if v >= -1e-4 and w >= -1e-4 and v + w <= 1.0002 then
							local s = if v + w > 1e-6 then between(a, between(b, c, w / (v + w)), v + w) else a
							local near = (s.p - at):Dot(way)
							if near > nearest then
								best, nearest = s, near
							end
						end
					end
				end
			end
		end
		return best
	end
	-- THE CLOUD CURLS: a spiral with a tail
	for _, curl in ipairs(curls) do
		local path: Path = {}
		for i = 0, 26 do
			local t = i / 26
			local angle = math.rad(curl.turn) + (t * 1.55) * 2 * math.pi
			local r = curl.size * (0.16 + 0.84 * t)
			local s = find(curl.x + curl.way * r * math.cos(angle), curl.y + r * math.sin(angle), curl.face)
			if s then
				local on = table.clone(s)
				table.insert(path, on)
			end
		end
		if #path > 20 then
			trim(path, false, math.max(0.024, curl.size * 0.24), math.max(HIGH, look.plate) + 0.008, true)
		end
	end
	-- THE STONES: a dome of jade in a gold ring
	for _, stone in ipairs(stones) do
		local s = find(stone.x, stone.y, stone.face)
		if s then
			local n = s.n.Unit
			local right = n:Cross(down).Unit
			local on = right:Cross(n)
			local lift = look.plate + 0.004
			local RINGS = { { 1, 0 }, { 0.80, 0.42 }, { 0.42, 0.66 } }
			local rows = {}
			for r, ring in ipairs(RINGS) do
				rows[r] = {}
				for i = 0, 9 do
					local a = i / 10 * 2 * math.pi
					rows[r][i] = point(s.p + (right * math.cos(a) + on * math.sin(a)) * (stone.size * ring[1]) + n * (lift + ring[2] * stone.size), s.ride)
				end
			end
			local crown = point(s.p + n * (lift + 0.72 * stone.size), s.ride)
			local flip = right:Cross(on):Dot(n) < 0
			local function jade(a: number, b: number, c: number, la: number, lb: number, lc: number)
				if flip then
					triangle(a, c, b, { "Heat", la, 0, lc, 0, lb, 0 })
				else
					triangle(a, b, c, { "Heat", la, 0, lb, 0, lc, 0 })
				end
			end
			-- (lit from its upper left, painted on, so it reads as a polished stone in any light)
			local function lit(r: number, i: number): number
				return math.clamp(0.42 + 0.34 * math.cos((i / 10) * 2 * math.pi - math.rad(235)) * RINGS[r][1] + 0.10 * r, 0.03, 0.97)
			end
			for r = 1, 2 do
				for i = 0, 9 do
					local j = (i + 1) % 10
					jade(rows[r][i], rows[r][j], rows[r + 1][j], lit(r, i), lit(r, j), lit(r + 1, j))
					jade(rows[r][i], rows[r + 1][j], rows[r + 1][i], lit(r, i), lit(r + 1, j), lit(r + 1, i))
				end
			end
			for i = 0, 9 do
				jade(rows[3][i], rows[3][(i + 1) % 10], crown, lit(3, i), lit(3, (i + 1) % 10), 0.9)
			end
			local ring: Path = {}
			for i = 0, 16 do
				local a = (i % 16) / 16 * 2 * math.pi
				local edge = table.clone(s)
				edge.p = s.p + (right * math.cos(a) + on * math.sin(a)) * (stone.size * 1.12)
				table.insert(ring, edge)
			end
			trim(ring, true, stone.size * 0.30, look.plate * 0.8, false, true)
		end
	end

	return { points = points, faces = out, colours = { "Lava" }, follow = if piece.follow then follow else nil, on = piece.on }, reads
end

return MuscleArmour
