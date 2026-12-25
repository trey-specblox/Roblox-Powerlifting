--!strict
--[[
	MuscleCords
	Server / Economy

	Solid HOOPS AND CORDS laid over a fitted piece of gear (the Full Volume set, References/Full Volume Set Design.md: a drum
	in the shape of a belt, a sleeve, a singlet). MuscleLaps builds the shell and hands this its surface; the hoops go
	round at the edges of each band and the cords run between them in V's, with a leather ear where two cords meet.

	A hoop is the line where the cloth crosses one height, so it goes round each leg of a singlet by itself. A cord is
	looked up on the outside of the cloth, and stops where there is none (between the legs, past an armhole).
	Every point keeps the joints of the cloth it lies on, so a cord bends with the knee it is tied round.
]]

local MuscleCords = {}

export type Look = {
	hoop: { band: string, radius: number, edge: number?, foot: number? }?, -- (`edge`: studs the first and last hoop stand in from the rim, `foot`: the last one follows the hem, this far above it)
	cord: { band: string, radius: number, pairs: number, from: number, to: number }?, -- V's once round; shares of a band
	ear: { band: string, radius: number, share: number }?, -- the thicker piece at the bottom of each V
	comb: Comb?,
	straps: Straps?,
	marks: Marks?,
	flames: { Flames }?,
}
-- BANDAGE STRIPS laid across the front and the back (Ryo Tachi's set): each from x, y to x, y, as shares of half the
-- waist's width (to the wearer's right) and of the piece's height.
export type Straps = { band: string, half: number, thick: number, front: { { number } }, back: { { number } } }
-- LINES DRAWN on the front and the back (Haruki Senpu's cloak): flat black strokes lying on it. Each is centred at x (shares
-- of half the waist's width, to the wearer's right) and y (a share of the piece's height); its points are x, y, x, y ... from
-- there, in half waists both ways, so a ring stays round. `closed`: its end meets its start.
export type Mark = { x: number, y: number, half: number, closed: boolean?, points: { number } }
export type Marks = { band: string, thick: number, front: { Mark }, back: { Mark } }
-- TONGUES OF AURA rising off the surface: `count` of them round the piece, rooted `from` down it (a share of its height),
-- `tall` (below 0: hanging down) and `wide` from-to in studs, their tips standing `off` studs away from it.
export type Flames = { band: string, count: number, from: number, spread: number?, tall: { number }, wide: { number }, off: number, sway: number? }
-- HONEYCOMB (the Golden Hive set): a grid of six-sided cells round the piece, walls of wax standing on the cloth, and
-- domed lids in some cells: `honey` and `wax` are the shares of cells that have one, the rest are empty and dark. Only whole cells.
export type Comb = {
	wall: string, radius: number, tall: number, -- the walls' material, half their thickness, how much taller than round
	cell: number?, rows: number?, -- a cell's width in studs, or as many rows as fill the piece
	honeyBand: string, waxBand: string, emptyBand: string, honey: number, wax: number, lid: number, -- (`lid`: how high a lid lies, studs)
}
export type Spot = { p: Vector3, n: Vector3, ride: { number }? }
type Corner = { p: Vector3, n: Vector3, up: Vector3, s: number, u: number, ride: { number }? }
export type Surface = {
	faces: { { Corner } }, -- the outside of the cloth: s = bands down from the first hoop, u = turns round
	hem: { Vector3 }, -- the cloth's lower edge
	first: number, last: number, -- the first and last hoop (whole bands)
	tall: number, -- one band, studs
	height: (number) -> number, -- how far the shell stands out at this many bands down (times the corner's `up`)
	blend: ({ number }?, { number }?, number) -> { number }?,
	bare: ((Vector3) -> boolean)?, -- nothing is laid here (under a belt)
	level: any?, -- (the same surface with its bands level, for flames on bands that wind round)
}
export type Out = {
	point: (key: string, p: Vector3, ride: { number }?) -> number,
	triangle: (a: number, b: number, c: number, read: { any }) -> (),
}

local HOOP_STEP, CORD_STEP = 0.17, 0.2
local HOOP_ARC = { -0.25, 0.2, 0.5, 0.8, 1.25 } -- (half turns: a hoop's section, open where it sits in the shell)
local CORD_ARC = { -0.15, 0.32, 0.68, 1.15 }

-- One line of spots as a solid ridge. `thick` and `bandOf` may change along it (an ear on a cord).
local made = 0
local function ridge(line: { Spot }, closed: boolean, arc: { number }, thick: (number) -> number, bandOf: (number) -> string, out: Out,
	tall: number?)
	local n = #line
	if n < 2 then
		return
	end
	made += 1
	local tag = "cord" .. made
	local rows: { { { number } } } = {}
	local along = table.create(n, 0)
	for i = 2, n do
		along[i] = along[i - 1] + (line[i].p - line[i - 1].p).Magnitude
	end
	local total = along[n] + (if closed then (line[1].p - line[n].p).Magnitude else 0)
	local places: { { Vector3 } } = {}
	local function section(i: number, r: number, name: string): ({ number }, { Vector3 })
		local before = if i > 1 then line[i - 1].p elseif closed then line[n].p else line[1].p
		local after = if i < n then line[i + 1].p elseif closed then line[1].p else line[n].p
		local way = after - before
		way = if way.Magnitude > 1e-5 then way.Unit else Vector3.xAxis
		local up = line[i].n - way * line[i].n:Dot(way)
		up = if up.Magnitude > 1e-4 then up.Unit else line[i].n
		local side = way:Cross(up)
		local ids, spots = {}, {}
		for k, a in ipairs(arc) do
			local p = line[i].p + (up * (math.sin(math.pi * a) + 0.25) * (tall or 1) - side * math.cos(math.pi * a)) * r
			spots[k] = p
			ids[k] = out.point(string.format("%s:%s%d.%d", tag, name, i, k), p, line[i].ride)
		end
		return ids, spots
	end
	local stop = if closed then n else n - 1
	local lastIds: { number }?, lastSpots: { Vector3 }?, lastThick = nil, nil, -1
	for i = 1, stop do
		local j = i % n + 1
		local r, band = thick(i), "Band:" .. bandOf(i)
		-- (a piece of one thickness shares its sections; where the thickness changes, each side has its own)
		local a, pa = lastIds, lastSpots
		if a == nil or lastThick ~= r then
			a, pa = section(i, r, "a")
		end
		local b, pb = section(j, r, "b")
		local x1 = along[i] * 0.33
		local x2 = (if j > i then along[j] else total) * 0.33
		for k = 1, #arc - 1 do
			local y1, y2 = (k - 1) / (#arc - 1), k / (#arc - 1)
			local A, B = a :: { number }, b
			out.triangle(A[k], A[k + 1], B[k + 1], { band, x1, y1, x1, y2, x2, y2 })
			out.triangle(A[k], B[k + 1], B[k], { band, x1, y1, x2, y2, x2, y1 })
		end
		-- (the ends of a cord, and of an ear, are closed)
		local function cap(ids: { number }, back: boolean)
			for k = 2, #arc - 1 do
				local read = { band, x1, 0.1, x1, 0.5, x1, 0.9 }
				if back then
					out.triangle(ids[1], ids[k + 1], ids[k], read)
				else
					out.triangle(ids[1], ids[k], ids[k + 1], read)
				end
			end
		end
		if not closed or lastThick ~= r then
			if (i == 1 and not closed) or (lastThick >= 0 and lastThick < r) then
				cap(a :: { number }, true)
			end
		end
		local nextThick = if i < stop then thick(i + 1) elseif closed then thick(1) else -1
		if nextThick < r then
			cap(b, false)
		end
		lastIds, lastSpots, lastThick = b, pb, r
		table.insert(places, pa :: { Vector3 })
	end
	table.clear(rows)
end

-- The same line with a spot every `step` studs, its corners a little rounded.
local function even(line: { Spot }, closed: boolean, step: number, blend: any): { Spot }
	local list = table.clone(line)
	if closed then
		table.insert(list, line[1])
	end
	local total = 0
	for i = 2, #list do
		total += (list[i].p - list[i - 1].p).Magnitude
	end
	local count = math.max(if closed then 6 else 1, math.round(total / step))
	local out: { Spot } = {}
	local i, gone = 2, 0
	for k = 0, if closed then count - 1 else count do
		local want = total * k / count
		while i < #list and gone + (list[i].p - list[i - 1].p).Magnitude < want do
			gone += (list[i].p - list[i - 1].p).Magnitude
			i += 1
		end
		local a, b = list[i - 1], list[i]
		local t = math.clamp((want - gone) / math.max((b.p - a.p).Magnitude, 1e-6), 0, 1)
		table.insert(out, { p = a.p:Lerp(b.p, t), n = a.n:Lerp(b.n, t), ride = blend(a.ride, b.ride, t) })
	end
	local soft: { Spot } = {}
	for k, spot in ipairs(out) do
		local before = out[k - 1] or (if closed then out[#out] else spot)
		local after = out[k + 1] or (if closed then out[1] else spot)
		local n = before.n + spot.n * 2 + after.n
		soft[k] = { p = spot.p * 0.5 + (before.p + after.p) * 0.25, n = if n.Magnitude > 1e-4 then n.Unit else spot.n, ride = spot.ride }
	end
	return soft
end

-- Every line where the cloth crosses the height `at` (or lies `off` studs from the hem), each in order.
local function crossings(surface: Surface, at: number, off: number?): { { line: { Spot }, closed: boolean } }
	local spots: { [string]: Spot } = {}
	local links: { [string]: { string } } = {}
	local function key(p: Vector3): string
		return string.format("%d,%d,%d", math.round(p.X * 400), math.round(p.Y * 400), math.round(p.Z * 400))
	end
	local far: { [string]: number } = {}
	local function toHem(p: Vector3): number
		local id = key(p)
		if far[id] == nil then
			local best = math.huge
			for _, q in ipairs(surface.hem) do
				best = math.min(best, (q - p).Magnitude)
			end
			far[id] = best
		end
		return far[id]
	end
	for _, face in ipairs(surface.faces) do
		if off and math.max(face[1].s, face[2].s, face[3].s) < at - 0.8 then
			continue
		end
		local ends: { string } = {}
		for k = 1, 3 do
			local a, b = face[k], face[k % 3 + 1]
			local da = if off then off - toHem(a.p) else a.s - at
			local db = if off then off - toHem(b.p) else b.s - at
			if (da >= 0) ~= (db >= 0) then
				local t = da / (da - db)
				local p = a.p:Lerp(b.p, t) + a.up:Lerp(b.up, t) * surface.height(if off then 0 else at)
				local id = key(p)
				spots[id] = spots[id] or { p = p, n = a.n:Lerp(b.n, t), ride = surface.blend(a.ride, b.ride, t) }
				table.insert(ends, id)
			end
		end
		if #ends == 2 and ends[1] ~= ends[2] and not (surface.bare and surface.bare(spots[ends[1]].p)) then
			for k = 1, 2 do
				links[ends[k]] = links[ends[k]] or {}
				table.insert(links[ends[k]], ends[3 - k])
			end
		end
	end
	local lines = {}
	local used: { [string]: boolean } = {}
	local function walk(start: string)
		local line, id, from = {}, start, ""
		local closed = false
		while true do
			used[id] = true
			table.insert(line, spots[id])
			local onward: string? = nil
			for _, other in ipairs(links[id]) do
				if other ~= from and not used[other] then
					onward = other
				elseif other == start and from ~= start and #line > 2 then
					closed = true
				end
			end
			if onward == nil then
				break
			end
			from, id = id, onward
		end
		if #line > 2 then
			table.insert(lines, { line = line, closed = closed })
		end
	end
	local names = {}
	for id in pairs(links) do
		table.insert(names, id)
	end
	table.sort(names) -- (the same piece every time)
	for _, id in ipairs(names) do
		if #links[id] == 1 and not used[id] then
			walk(id)
		end
	end
	for _, id in ipairs(names) do
		if not used[id] then
			walk(id)
		end
	end
	return lines
end

-- The outermost cloth at `u` turns round and `s` bands down, or nil.
local BINS = 72
local function finder(surface: Surface, middle: Vector3, down: Vector3): (number, number) -> Spot?
	local bins: { { { Corner } } } = {}
	for i = 1, BINS do
		bins[i] = {}
	end
	for _, face in ipairs(surface.faces) do
		local low = math.min(face[1].u, face[2].u, face[3].u)
		local high = math.max(face[1].u, face[2].u, face[3].u)
		for b = math.floor(low * BINS), math.floor(high * BINS) do
			table.insert(bins[b % BINS + 1], face)
		end
	end
	return function(u: number, s: number): Spot?
		local best: Spot?, far = nil, -1
		for _, face in ipairs(bins[math.floor(u * BINS) % BINS + 1]) do
			local a, b, c = face[1], face[2], face[3]
			local x = u - math.round(u - (a.u + b.u + c.u) / 3)
			local area = (b.u - a.u) * (c.s - a.s) - (c.u - a.u) * (b.s - a.s)
			if math.abs(area) > 1e-9 then
				local v = ((x - a.u) * (c.s - a.s) - (c.u - a.u) * (s - a.s)) / area
				local w = ((b.u - a.u) * (s - a.s) - (x - a.u) * (b.s - a.s)) / area
				if v >= -1e-3 and w >= -1e-3 and v + w <= 1.001 then
					local p = a.p + (b.p - a.p) * v + (c.p - a.p) * w
						+ (a.up + (b.up - a.up) * v + (c.up - a.up) * w) * surface.height(s)
					local out = p - middle
					out -= down * out:Dot(down)
					if out.Magnitude > far then
						far = out.Magnitude
						local ride = surface.blend(a.ride, b.ride, math.clamp(v / math.max(1 - w, 1e-3), 0, 1))
						best = { p = p, n = a.n + (b.n - a.n) * v + (c.n - a.n) * w, ride = surface.blend(ride, c.ride, math.clamp(w, 0, 1)) }
					end
				end
			end
		end
		return best
	end
end

local WALL_ARC = { -0.1, 0.36, 0.64, 1.1 }
local function comb(look: Comb, surface: Surface, middle: Vector3, down: Vector3, out: Out)
	local find = finder(surface, middle, down)
	local long = (surface.last - surface.first) * surface.tall
	-- (how far round it is, on average: the cells come out as wide as they are asked to be)
	local reach, count = 0, 0
	for _, face in ipairs(surface.faces) do
		local off = face[1].p - middle
		reach += (off - down * off:Dot(down)).Magnitude
		count += 1
	end
	if count == 0 then
		return
	end
	local cell = look.cell or long * 0.8 / (1.1547 + 0.866 * ((look.rows or 1) - 1))
	local round = math.max(6, math.round(2 * math.pi * reach / count / cell))
	local rowTall = cell * 0.866 / surface.tall
	local rows = look.rows or math.max(1, math.floor((long - cell * 1.1547) / (cell * 0.866)) + 1)
	local start = (surface.first + surface.last) / 2 - rowTall * (rows - 1) / 2
	-- A corner of the grid: `x` in half cells round, `y` in quarters of a cell's height down (three to a row).
	local corners: { [string]: Spot | false } = {}
	local function at(x: number, y: number): Spot?
		x %= round * 2
		local id = x .. "," .. y
		if corners[id] == nil then
			local s = start + y / 3 * rowTall
			local spot = if s > surface.first + 0.005 and s < surface.last - 0.005 then find(x / (round * 2), s) else nil
			if spot and surface.bare and surface.bare(spot.p) then
				spot = nil
			end
			corners[id] = spot or false
		end
		return corners[id] or nil
	end
	local random = Random.new(41)
	local walls: { [string]: boolean } = {}
	local RING = { { 0, -2 }, { 1, -1 }, { 1, 1 }, { 0, 2 }, { -1, 1 }, { -1, -1 } }
	for r = 0, rows - 1 do
		for c = 0, round - 1 do
			local x, y = 2 * c + r % 2, 3 * r
			local ring: { Spot } = {}
			local whole = true
			local sides: { { any } } = {}
			for k, off in ipairs(RING) do
				local nextOff = RING[k % 6 + 1]
				local x1, y1, x2, y2 = (x + off[1]) % (round * 2), y + off[2], (x + nextOff[1]) % (round * 2), y + nextOff[2]
				local a, b = at(x1, y1), at(x2, y2)
				if a then
					ring[k] = a
				else
					whole = false
				end
				if a and b then
					local far = (a.p - b.p).Magnitude
					if far > cell * 1.5 then
						whole = false -- (across a gap: from one leg to the other)
					elseif far > 0.02 then
						local one, two = x1 .. "," .. y1, x2 .. "," .. y2
						local id = if one < two then one .. "|" .. two else two .. "|" .. one
						table.insert(sides, { id, a, b })
					end
				end
			end
			local roll = random:NextNumber()
			local centre = if whole then at(x, y) else nil
			if centre then
				for _, side in ipairs(sides) do
					if not walls[side[1]] then
						walls[side[1]] = true
						ridge({ side[2], side[3] }, false, WALL_ARC, function()
							return look.radius
						end, function()
							return look.wall
						end, out, look.tall)
					end
				end
				local honey = roll < look.honey
				local empty = roll >= look.honey + look.wax
				local band = "Band:" .. (if honey then look.honeyBand elseif empty then look.emptyBand else look.waxBand)
				local tag = string.format("lid%d.%d.", r, c)
				local n = centre.n.Unit
				local lift = if empty then 0.012 else look.lid * (if honey then 0.8 + 0.5 * random:NextNumber() else 1)
				local mean = Vector3.zero
				for _, spot in ipairs(ring) do
					mean += spot.p / 6
				end
				local top = out.point(tag .. "0", mean + n * (if empty then 0.01 else lift * 1.7 + 0.01), centre.ride)
				local ids, spots = {}, {}
				for k, spot in ipairs(ring) do
					spots[k] = spot.p + (mean - spot.p) * 0.06 + spot.n * lift * 0.6
					ids[k] = out.point(tag .. k, spots[k], spot.ride)
				end
				-- (each lid reads its own patch of the picture)
				local px = random:NextNumber()
				local function read(k: number): (number, number)
					return px + RING[k][1] * 0.055, 0.5 + RING[k][2] * 0.21
				end
				for k = 1, 6 do
					local j = k % 6 + 1
					local ax, ay = read(k)
					local bx, by = read(j)
					if (spots[k] - mean):Cross(spots[j] - mean):Dot(n) > 0 then
						out.triangle(top, ids[k], ids[j], { band, px, 0.5, ax, ay, bx, by })
					else
						out.triangle(top, ids[j], ids[k], { band, px, 0.5, bx, by, ax, ay })
					end
				end
			end
		end
	end
end

-- `front` and `outer`: the wearer's front (or back) and the way x runs.
local STRAP_ARC = { -0.22, 0.1, 0.3, 0.7, 0.9, 1.22 }
-- One side of the cloth, flat: a finder (x along `outer`, y down, studs), half the waist's width, the top and the height.
local function sideOf(surface: Surface, middle: Vector3, down: Vector3, front: Vector3, outer: Vector3): ((number, number) -> Spot?, number, number, number)
	-- this side of the cloth, flat: x along `outer`, y down
	local list: { { any } } = {}
	local top, bottom, half = math.huge, -math.huge, 0
	for _, face in ipairs(surface.faces) do
		for k = 1, 3 do
			local y = (face[k].p - middle):Dot(down)
			top, bottom = math.min(top, y), math.max(bottom, y)
		end
	end
	local tall = bottom - top
	for _, face in ipairs(surface.faces) do
		local xs, ys, facing = {}, {}, 0
		for k = 1, 3 do
			local d = face[k].p - middle
			xs[k], ys[k] = d:Dot(outer), d:Dot(down)
			facing += face[k].n:Dot(front)
		end
		if facing > 0.15 then
			table.insert(list, { face, xs, ys })
			if math.abs(ys[1] - top - 0.5 * tall) < 0.05 * tall then
				half = math.max(half, math.abs(xs[1]))
			end
		end
	end
	local function find(x: number, y: number): Spot?
		local best: Spot?, far = nil, -math.huge
		for _, one in ipairs(list) do
			local f, X, Y = one[1], one[2], one[3]
			local area = (X[2] - X[1]) * (Y[3] - Y[1]) - (X[3] - X[1]) * (Y[2] - Y[1])
			if math.abs(area) > 1e-9 then
				local v = ((x - X[1]) * (Y[3] - Y[1]) - (X[3] - X[1]) * (y - Y[1])) / area
				local w = ((X[2] - X[1]) * (y - Y[1]) - (x - X[1]) * (Y[2] - Y[1])) / area
				if v >= -1e-3 and w >= -1e-3 and v + w <= 1.001 then
					local a, b, c = f[1], f[2], f[3]
					local s = a.s + (b.s - a.s) * v + (c.s - a.s) * w
					local p = a.p + (b.p - a.p) * v + (c.p - a.p) * w + (a.up + (b.up - a.up) * v + (c.up - a.up) * w) * surface.height(s)
					if (p - middle):Dot(front) > far then
						far = (p - middle):Dot(front)
						local n = a.n + (b.n - a.n) * v + (c.n - a.n) * w
						local ride = surface.blend(a.ride, b.ride, math.clamp(v / math.max(1 - w, 1e-3), 0, 1))
						best = { p = p, n = if n.Magnitude > 1e-3 then n.Unit else front, ride = surface.blend(ride, c.ride, math.clamp(w, 0, 1)) }
					end
				end
			end
		end
		return best
	end
	return find, half, top, tall
end

local function layMarks(look: Marks, marks: { Mark }, surface: Surface, middle: Vector3, down: Vector3, front: Vector3, outer: Vector3, out: Out)
	local find, half, top, tall = sideOf(surface, middle, down, front, outer)
	for _, mark in ipairs(marks) do
		local line: { Spot } = {}
		local whole = true
		local function finish()
			if #line > 2 then
				ridge(line, mark.closed == true and whole, STRAP_ARC, function(i)
					-- (a stroke thins out at its ends)
					local t = if mark.closed then 1 else math.min(1, 0.35 + 0.65 * math.min(i - 1, #line - i) / math.max(2, #line * 0.16))
					return mark.half * t
				end, function()
					return look.band
				end, out, look.thick / mark.half)
			end
			line = {}
		end
		local count = #mark.points // 2
		local last = if mark.closed then count else count - 1
		for i = 1, last do
			local j = i % count + 1
			local a = Vector2.new((mark.x + mark.points[i * 2 - 1]) * half, top + mark.y * tall + mark.points[i * 2] * half)
			local b = Vector2.new((mark.x + mark.points[j * 2 - 1]) * half, top + mark.y * tall + mark.points[j * 2] * half)
			local steps = math.max(1, math.round((b - a).Magnitude / 0.09))
			for k = 0, if i == last and not mark.closed then steps else steps - 1 do
				local at = a:Lerp(b, k / steps)
				local spot = find(at.X, at.Y)
				if spot and not (surface.bare and surface.bare(spot.p)) then
					table.insert(line, spot)
				else
					whole = false
					finish()
				end
			end
		end
		finish()
	end
end

local function layStraps(look: Straps, lines: { { number } }, surface: Surface, middle: Vector3, down: Vector3, front: Vector3, outer: Vector3, out: Out)
	local find, half, top, tall = sideOf(surface, middle, down, front, outer)
	for index, one in ipairs(lines) do
		local from, to = Vector2.new(one[1] * half, top + one[2] * tall), Vector2.new(one[3] * half, top + one[4] * tall)
		local steps = math.ceil((to - from).Magnitude / 0.14)
		local line: { Spot } = {}
		for k = 0, steps do
			local t = k / steps
			-- (a little slack: no strip is a ruler's line)
			local spot = find(from.X + (to.X - from.X) * t, from.Y + (to.Y - from.Y) * t + 0.05 * tall * (one[5] or 0) * math.sin(math.pi * t))
			if spot and not (surface.bare and surface.bare(spot.p)) then
				spot.p += spot.n * look.thick * 0.25 * index
				table.insert(line, spot)
			elseif #line > 0 then
				break
			end
		end
		-- (it lies over the folds, not down into each of them)
		for _ = 1, 4 do
			for k = 2, #line - 1 do
				local between = (line[k - 1].p + line[k + 1].p) / 2
				local lift = (between - line[k].p):Dot(line[k].n)
				line[k].p += line[k].n * math.max(lift, 0) + (between - line[k].p - line[k].n * lift) * 0.5
				line[k].n = (line[k - 1].n + line[k].n + line[k + 1].n).Unit
			end
		end
		ridge(line, false, STRAP_ARC, function()
			return look.half
		end, function()
			return look.band
		end, out, look.thick / look.half)
	end
end

-- One tongue: a flat lick of smoke, closed all round, thin at its tip.
local TONGUE_STEPS = 9
local function layFlames(look: Flames, surface: Surface, middle: Vector3, down: Vector3, out: Out, seed: number)
	local find = finder(surface, middle, down)
	local random = Random.new(seed)
	local long = surface.last - surface.first
	for i = 1, look.count do
		local u0 = (i + random:NextNumber(-0.35, 0.35)) / look.count
		local s0 = surface.first + long * (look.from + (look.spread or 0) * random:NextNumber(-1, 1))
		-- (every third one tall, the rest low: an even row reads as grass)
		local size = if i % 4 == 0 then random:NextNumber(0.75, 1) elseif i % 4 == 2 then random:NextNumber(0.3, 0.5) else random:NextNumber(0, 0.16)
		local tall = look.tall[1] + (look.tall[2] - look.tall[1]) * size
		local wide = look.wide[1] + (look.wide[2] - look.wide[1]) * (0.4 * size + 0.6 * random:NextNumber())
		local sway, turnBy = (look.sway or 0.12) * random:NextNumber(0.6, 1), if i % 5 == 0 then -0.5 else 1 -- (one wind for all, a few against it)
		local root = find(u0, s0)
		if root == nil or (surface.bare and surface.bare(root.p)) then
			continue
		end
		local flat = root.p - middle
		local girth = math.max(0.3, 2 * math.pi * (flat - down * flat:Dot(down)).Magnitude)
		local line: { Spot }, places: { Vector2 } = {}, {}
		for k = 0, TONGUE_STEPS do
			local t = k / TONGUE_STEPS
			local bend = turnBy * sway * (1.5 * t ^ 2.2 + 0.16 * math.sin(t * 6.0)) * tall / girth -- (up first, then the wind takes its tip)
			local spot = find(u0 + bend, s0 - t * tall / surface.tall)
			local last = line[#line]
			if spot and last and (spot.p - last.p).Magnitude > 2.6 * math.abs(tall) / TONGUE_STEPS + 0.05 then
				spot = nil
			end
			if spot then
				spot.n = if spot.n.Magnitude > 1e-3 then spot.n.Unit else root.n
			elseif last then
				-- (past the edge of the cloth: on up, and a little outward)
				spot = { p = last.p - down * tall / TONGUE_STEPS + last.n * 0.10 * math.abs(tall) / TONGUE_STEPS, n = last.n, ride = last.ride }
			end
			if spot then
				table.insert(line, spot)
				table.insert(places, Vector2.new(u0 + bend, s0 - t * tall / surface.tall))
			end
		end
		if #line <= TONGUE_STEPS then
			continue
		end
		local rings: { { number } } = {}
		made += 1
		for k, spot in ipairs(line) do
			local t = (k - 1) / TONGUE_STEPS
			local way = (line[math.min(k + 1, #line)].p - line[math.max(k - 1, 1)].p).Unit
			local side = way:Cross(spot.n)
			side = if side.Magnitude > 1e-3 then side.Unit else way:Cross(Vector3.yAxis).Unit
			local up = side:Cross(way).Unit
			-- (its root is broad and runs into its neighbours', then a long thin point)
			local w = wide * 0.5 * (0.52 * (1 - t) ^ 3.2 + 0.48 * (1 - t ^ 1.7) * (1 - 0.35 * t))
			local h = math.min(w * 0.35, 0.05)
			local rise = 0.028 + look.off * t ^ 1.7
			local at = spot.p + spot.n * rise
			-- (its two edges lie on the surface too, or a narrow limb would come through them)
			local function edgeAt(way2: number): Vector3
				local flatOut = at + side * w * way2
				for _, turned in ipairs({ w / girth, -w / girth }) do
					local on = find(places[k].X + turned, places[k].Y)
					if on and (on.p - spot.p):Dot(side) * way2 > 0.3 * w then
						local p = on.p + (if on.n.Magnitude > 1e-3 then on.n.Unit else spot.n) * rise
						return if (p - flatOut).Magnitude < 0.8 * w + 0.06 then p else flatOut
					end
				end
				return flatOut
			end
			local id = string.format("tongue%d.%d.", made, k)
			rings[k] = if k == #line then { out.point(id .. "t", at, spot.ride) }
				else { out.point(id .. "a", edgeAt(-1), spot.ride), out.point(id .. "b", at + up * h, spot.ride),
					out.point(id .. "c", edgeAt(1), spot.ride), out.point(id .. "d", at - up * h, spot.ride) }
		end
		local band = "Band:" .. look.band
		local V = { 0, 0.5, 1, 0.5, 0 }
		for k = 1, #rings - 1 do
			local a, b = rings[k], rings[k + 1]
			local x1, x2 = (u0 + (k - 1) * 0.04), (u0 + k * 0.04)
			for c = 1, 4 do
				local d = c % 4 + 1
				if #b == 1 then
					out.triangle(a[c], a[d], b[1], { band, x1, V[c], x1, V[c + 1], x2, 0.5 })
				else
					out.triangle(a[c], a[d], b[d], { band, x1, V[c], x1, V[c + 1], x2, V[c + 1] })
					out.triangle(a[c], b[d], b[c], { band, x1, V[c], x2, V[c + 1], x2, V[c] })
				end
			end
		end
	end
end

function MuscleCords.lay(look: Look, surface: Surface, middle: Vector3, down: Vector3, out: Out, front: Vector3?, outer: Vector3?)
	local hoop, cord, ear = look.hoop, look.cord, look.ear
	if look.straps and front and outer then
		layStraps(look.straps, look.straps.front, surface, middle, down, front, outer, out)
		layStraps(look.straps, look.straps.back, surface, middle, down, -front, outer, out)
	end
	if look.marks and front and outer then
		layMarks(look.marks, look.marks.front, surface, middle, down, front, outer, out)
		layMarks(look.marks, look.marks.back, surface, middle, down, -front, outer, out)
	end
	for i, flames in ipairs(look.flames or {}) do
		layFlames(flames, surface.level or surface, middle, down, out, 77 * i + flames.count)
	end
	if look.comb then
		comb(look.comb, surface, middle, down, out)
	end
	if hoop then
		for band = surface.first, surface.last do
			local inset = (hoop.edge or 0) / surface.tall
			local at = if band == surface.first then band + inset elseif band == surface.last then band - inset else band
			for _, found in ipairs(crossings(surface, at, if band == surface.last and #surface.hem > 0 then hoop.foot else nil)) do
				local line = even(found.line, found.closed, HOOP_STEP, surface.blend)
				ridge(line, found.closed, HOOP_ARC, function()
					return hoop.radius
				end, function()
					return hoop.band
				end, out)
			end
		end
	end
	if cord then
		local find = finder(surface, middle, down)
		for band = surface.first, surface.last - 1 do
			-- (measured in turns: how far round a step goes depends on how wide the piece is there)
			local girth = 0
			for k = 0, 11 do
				local spot = find(k / 12, band + 0.5)
				if spot then
					local flat = spot.p - middle
					girth = math.max(girth, 2 * math.pi * (flat - down * flat:Dot(down)).Magnitude)
				end
			end
			if girth <= 0 then
				continue
			end
			local slope = girth / (2 * cord.pairs)
			local each = math.max(3, math.ceil(math.sqrt(slope ^ 2 + ((cord.to - cord.from) * surface.tall) ^ 2) / CORD_STEP))
			local steps = each * 2 * cord.pairs
			local line: { Spot }, isEar: { boolean } = {}, {}
			local function finish(closed: boolean)
				if #line > 2 then
					ridge(line, closed, CORD_ARC, function(i)
						return if ear and isEar[i] then ear.radius else cord.radius
					end, function(i)
						return if ear and isEar[i] then ear.band else cord.band
					end, out)
				end
				line, isEar = {}, {}
			end
			local broken = false
			for k = 0, steps - 1 do
				local phase = (k / each) % 2 -- 0 up at the top hoop, 1 down at the bottom one
				local drop = if phase <= 1 then phase else 2 - phase
				-- (every other band the other way up, so the V's of neighbours meet at their hoop)
				local spot = find((k + (if band % 2 == 0 then 0 else each)) / steps, band + cord.from + (cord.to - cord.from) * drop)
				local last = line[#line]
				if spot == nil or (surface.bare and surface.bare(spot.p)) or (last and (last.p - spot.p).Magnitude > 3.2 * CORD_STEP) then
					broken = true
					finish(false)
				end
				if spot and not (surface.bare and surface.bare(spot.p)) then
					spot.n = if spot.n.Magnitude > 1e-4 then spot.n.Unit else spot.n
					table.insert(line, spot)
					-- (the piece from this spot to the next lies in the ear)
					local middlePhase = phase + 0.5 / each
					table.insert(isEar, ear ~= nil and math.abs(middlePhase - 1) < ear.share)
				end
			end
			finish(not broken)
		end
	end
end

return MuscleCords
