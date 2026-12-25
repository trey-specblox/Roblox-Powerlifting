--!strict
--[[
	MuscleCrust
	Server / Economy

	Turns a fitted piece of gear into LAVA IN THE SHAPE OF THAT PIECE (the Lava set; user 2026-12-23: "i dont want it to be
	where its like a singlet designed as lava, i want players to wear lava in the shape as a singlet"). From the piece's own
	points and triangles (MuscleGearFit, MuscleGearLimbs) it makes a new piece:

	  * the MOLTEN layer: the piece's own surface, lumpy, glowing all over. No piping, stripes, stitches or tails: every
	    colour of the cloth becomes the same melt (or is left out: `drop`);
	  * the CRUST: loose chunks of black rock floating on it, each a real 3D block with its own size, height and broken
	    corners, red hot where it meets the melt. Closer together high up, wider apart toward the lower edge. They hang
	    over the edges, so no edge is a clean line;
	  * DRIPS of melt along the lower edges.

	The fit is not changed: the melt lies where the cloth lay (+ up to `lumps`), and nothing goes into the body. Each chunk
	follows the joints of the spot it sits on as ONE stiff piece, so rock never bends; the melt stretches between them.
	The same body always gets the same chunks (a fixed seed).

	PERFORMANCE: made once per body and piece, then copied (MuscleWear). 20 to 35 triangles a chunk, 45 a drip: a whole
	set is two to three times the triangles of a plain one, on the few who wear it.
]]

local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleCrust = {}

export type Look = {
	spacing: number, -- how far apart the chunks are, studs
	height: { number }, -- how far they stand off the melt, least and most
	gap: { number }, -- how wide the melt shows between them: at the top, at the lower edge
	bare: { number }, -- the share of chunks missing: at the top, at the lower edge
	lumps: number, -- how lumpy the melt is
	drips: number, -- drips a stud of lower edge
	dripLength: { number },
	crust: { [string]: boolean }, -- the piece's colours that carry chunks
	drop: { [string]: boolean }?, -- its colours left out
	keep: { [string]: boolean }?, -- its colours that stay as they are (a belt's lever)
	slabs: number?, -- instead of loose chunks: one ring of cast slabs, each about this wide (the belt)
	fill: number?, -- small chunks, this share of the usual size, put into the holes the others left (Sun Wukong's stone)
	closed: boolean?, -- each chunk is rock all round, its sides and underside too (or its sides glow like cooling lava)
	reach: number?, -- how far a chunk grows toward its neighbours (1 = as lava does; more = thinner cracks)
	middleClear: number?, -- no drips closer to the body's middle line than this
}
export type Frame = { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }
-- What each triangle's corners read: (kind, x, y) per corner; MuscleSkin turns them into places in the picture.
export type Corner = { number }

type Sample = { p: Vector3, n: Vector3, f: number, u: number, v: number, s: number }

local function hash(cell: number)
	local map: { [number]: { [number]: { [number]: { number } } } } = {}
	local function key(x: number): number
		return math.floor(x / cell)
	end
	local function add(p: Vector3, id: number)
		local a = map[key(p.X)] or {}
		map[key(p.X)] = a
		local b = a[key(p.Y)] or {}
		a[key(p.Y)] = b
		local c = b[key(p.Z)] or {}
		b[key(p.Z)] = c
		table.insert(c, id)
	end
	local function near(p: Vector3, reach: number, each: (number) -> ())
		for x = key(p.X - reach), key(p.X + reach) do
			local a = map[x]
			if a then
				for y = key(p.Y - reach), key(p.Y + reach) do
					local b = a[y]
					if b then
						for z = key(p.Z - reach), key(p.Z + reach) do
							for _, id in ipairs(b[z] or {}) do
								each(id)
							end
						end
					end
				end
			end
		end
	end
	return add, near
end

--[[
	The new piece, and what each of its triangles reads from the picture: `reads[t]` = { kind, x1, y1, x2, y2, x3, y3 } for
	triangle t (1-based). Kinds: "Melt" (x = turn round the body 0..1, y = studs down from the top), "Rock" (studs across
	and up on a chunk's face), "Heat" (x = how hot, 0 rock .. 1 white hot), or "Keep:<colour>".

	`under` = { from, to }: heights (y) another piece covers (the belt over the singlet): no chunk reaches in there.
]]
function MuscleCrust.build(piece: MuscleGear.Piece, look: Look, frame: Frame, seed: number, under: { number }?): (MuscleGear.Piece, { { any } })
	local random = Random.new(seed)
	local count = #piece.points // 3
	local P = table.create(count, Vector3.zero)
	for i = 1, count do
		P[i] = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
	end
	local low, high = math.huge, -math.huge
	for _, p in ipairs(P) do
		local s = (p - frame.at):Dot(frame.down)
		low, high = math.min(low, s), math.max(high, s)
	end
	local span = math.max(high - low, 1e-3)
	local function depth(p: Vector3): number
		return math.clamp(((p - frame.at):Dot(frame.down) - low) / span, 0, 1)
	end
	local function turn(p: Vector3): number
		local d = p - frame.at
		return 0.25 - math.atan2(d:Dot(frame.outer), d:Dot(frame.front)) / (2 * math.pi)
	end

	-- the cloth's faces, their way out, and every point's (shared by all points in one place, so no lump tears a seam)
	local spots: { [string]: Vector3 } = {}
	local function spotKey(p: Vector3): string
		return string.format("%d,%d,%d", math.round(p.X * 500), math.round(p.Y * 500), math.round(p.Z * 500))
	end
	local keys = table.create(count, "")
	for i, p in ipairs(P) do
		keys[i] = spotKey(p)
	end
	local faces: { { any } } = {}
	local area = 0
	for f = 1, #piece.faces, 4 do
		local name = piece.colours[piece.faces[f + 3] + 1]
		if not (look.drop and look.drop[name]) then
			local a, b, c = piece.faces[f] + 1, piece.faces[f + 1] + 1, piece.faces[f + 2] + 1
			local cross = (P[b] - P[a]):Cross(P[c] - P[a])
			local size = cross.Magnitude / 2
			if size > 1e-7 then
				table.insert(faces, { a, b, c, name, size, cross.Unit })
				for _, i in ipairs({ a, b, c }) do
					spots[keys[i]] = (spots[keys[i]] or Vector3.zero) + cross
				end
				if look.crust[name] then
					area += size
				end
			end
		end
	end

	local points: { number } = {}
	local follow: { { number } } = {}
	local out: { number } = {}
	local reads: { { any } } = {}
	local function point(p: Vector3, rides: { number }?): number
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		if rides then
			table.insert(follow, rides)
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

	-- THE MELT: the cloth's own surface, lumpy, its lower edge run down in tongues.
	local function droop(p: Vector3): number
		if look.drips <= 0 then
			return 0
		end
		local near = math.clamp(1 - (1 - depth(p)) * span / 0.22, 0, 1)
		if near <= 0 then
			return 0
		end
		local wave = math.noise(p.X * 3.1 + seed % 53, p.Z * 3.1, 3.7) + 0.45 * math.noise(p.X * 8, p.Z * 8, 9.1)
		return near * near * look.dripLength[2] * 0.8 * math.clamp(wave * 1.7 + 0.12, -0.12, 1)
	end
	local moved = table.create(count, -1)
	local kept: { [number]: number } = {}
	for i, p in ipairs(P) do
		local n = spots[keys[i]]
		if n then
			-- (two layers back to back cancel out: that point stays where the cloth had it)
			local way = if n.Magnitude > 1e-6 then n.Unit else Vector3.zero
			local lump = 0.5 + math.noise(p.X * 2.6 + seed % 97, p.Y * 2.6, p.Z * 2.6) + 0.5 * math.noise(p.X * 6, p.Y * 6 + 5, p.Z * 6)
			moved[i] = point(p + way * look.lumps * math.clamp(lump, 0, 1) + frame.down * droop(p), if piece.follow then piece.follow[i] else nil)
		end
	end
	for _, face in ipairs(faces) do
		local a, b, c, name = face[1], face[2], face[3], face[4]
		if look.keep and look.keep[name] then
			-- (its own points, so the metal stays sharp and unmoved)
			local ids = {}
			for k, i in ipairs({ a, b, c }) do
				kept[i] = kept[i] or point(P[i], if piece.follow then piece.follow[i] else nil)
				ids[k] = kept[i]
			end
			triangle(ids[1], ids[2], ids[3], { "Keep:" .. name, 0, 0, 0, 0, 0, 0 })
		else
			local middle = turn((P[a] + P[b] + P[c]) / 3)
			local read: { any } = { "Melt" }
			for _, i in ipairs({ a, b, c }) do
				local u = turn(P[i])
				table.insert(read, u - math.round(u - middle))
				table.insert(read, depth(P[i]) * span)
			end
			triangle(moved[a], moved[b], moved[c], read)
		end
	end

	-- Spots all over the outside, evenly by area.
	local samples: { Sample } = {}
	local each = look.spacing * look.spacing / 26
	local owed = 0
	for f, face in ipairs(faces) do
		if look.crust[face[4]] then
			owed += face[5] / each
			while owed > 0 do
				owed -= 1
				local u, v = random:NextNumber(), random:NextNumber()
				if u + v > 1 then
					u, v = 1 - u, 1 - v
				end
				local p = P[face[1]] * (1 - u - v) + P[face[2]] * u + P[face[3]] * v
				table.insert(samples, { p = p, n = face[6], f = f, u = u, v = v, s = 0 })
			end
		end
	end
	-- (not the cloth's inside, its folded-in lips or its hidden under-layer, and not where the other thigh nearly touches:
	--  something lies over those)
	local cell = look.spacing / 2
	local addSample, nearSample = hash(cell)
	for i, sample in ipairs(samples) do
		addSample(sample.p, i)
	end
	local outside: { [number]: boolean } = {}
	for i, sample in ipairs(samples) do
		local covered = false
		for _, reach in ipairs({ 0.1, 0.26, 0.42 }) do
			if not covered then
				nearSample(sample.p + sample.n * reach, 0.16, function(j)
					local d = samples[j].p - sample.p
					local up = d:Dot(sample.n)
					local beside = (d - sample.n * up).Magnitude
					-- (wide enough never to slip between two spots: a rock on a hidden layer is unseen and keeps others away)
					if beside < 0.14 and up > 0.02 + beside * 0.25 and up < (if samples[j].n:Dot(sample.n) > 0 then 0.5 else 0.2) then
						covered = true
					end
				end)
			end
		end
		-- (a lining: its other face is just behind it and it looks in at the limb)
		local radial = sample.p - frame.at
		radial -= frame.down * radial:Dot(frame.down)
		if not covered and sample.n:Dot(radial) < 0 then
			nearSample(sample.p - sample.n * 0.06, 0.12, function(j)
				if samples[j].n:Dot(sample.n) < -0.3 then
					covered = true
				end
			end)
		end
		outside[i] = not covered
	end

	-- (with `fill` every spot must be right, or a chunk on a hidden layer keeps others off the cloth over it: so, exactly, is
	--  there a face of the piece straight out from the spot? The first one met decides: one that looks the same way means
	--  the spot is inside the piece, however deep; one that looks back at it, such as the other thigh, covers it from near)
	if look.fill then
		for i, sample in ipairs(samples) do
			local covered = false
			local tried: { [number]: boolean } = { [sample.f] = true }
			local first, inside = math.huge, false
			for step = 0, 22 do
				if first < math.huge then
					break
				end
				nearSample(sample.p + sample.n * (0.05 + step * 0.11), 0.17, function(j)
					local f = samples[j].f
					if tried[f] then
						return
					end
					tried[f] = true
					local face = faces[f]
					local corner = P[face[1]]
					local e1, e2 = P[face[2]] - corner, P[face[3]] - corner
					local h = sample.n:Cross(e2)
					local det = e1:Dot(h)
					if math.abs(det) < 1e-9 then
						return
					end
					local from = sample.p - corner
					local u = from:Dot(h) / det
					local q = from:Cross(e1)
					local v = sample.n:Dot(q) / det
					local far = e2:Dot(q) / det
					if u >= 0 and v >= 0 and u + v <= 1 and far > 0.012 and far < first then
						first, inside = far, face[6]:Dot(sample.n) > 0
					end
				end)
			end
			covered = first < 0.2 or (inside and first < math.huge)
			local radial = sample.p - frame.at
			radial -= frame.down * radial:Dot(frame.down)
			if not covered and sample.n:Dot(radial) < 0 then
				nearSample(sample.p - sample.n * 0.06, 0.12, function(j)
					if samples[j].n:Dot(sample.n) < -0.3 then
						covered = true
					end
				end)
			end
			outside[i] = not covered
		end
	end

	-- THE CRUST: where each chunk sits.
	-- (with `fill`, no chunk on a turned-in edge that faces up or down: too thin to keep, it still kept others off the hip)
	-- (with `fill`, no chunk's middle right at the belt's edge: cut off there it would be a splinter, dropped, and a hole)
	local clear = if look.fill then look.spacing * 0.24 else 0
	type Seed = { key: number, p: Vector3, n: Vector3, rides: { number }?, deep: number, bare: boolean, size: number }
	local seeds: { Seed } = {}
	local addSeed, nearSeed = hash(look.spacing)
	-- (big ones first, then smaller and smaller ones into what is left: no two sizes alike)
	local order = table.create(#samples, 0)
	for i in ipairs(samples) do
		order[i] = i
	end
	random:Shuffle(order)
	for turnAt, i in ipairs(if look.slabs then {} else order) do
		local sample = samples[i]
		if outside[i] and not (look.fill and math.abs(sample.n:Dot(frame.down)) > 0.72)
			and not (under and sample.p.Y > under[1] - clear and sample.p.Y < under[2] + clear) then
			local size = 1.35 - 0.8 * math.min(1, turnAt / #order * 1.6)
			local free = true
			nearSeed(sample.p, look.spacing * 1.35, function(j)
				if (seeds[j].p - sample.p).Magnitude < look.spacing * 0.92 * (seeds[j].size + size) / 2 then
					free = false
				end
			end)
			if free then
				-- a chunk is stiff: it rides on the joints of the nearest corner under it
				local face = faces[sample.f]
				local w = { 1 - sample.u - sample.v, sample.u, sample.v }
				local best = if w[1] >= w[2] and w[1] >= w[3] then 1 elseif w[2] >= w[3] then 2 else 3
				local deep = depth(sample.p)
				-- (its way out: evened over the faces round it, so it lies flat on them)
				local n = sample.n
				nearSample(sample.p, look.spacing * 0.35, function(j)
					if outside[j] and samples[j].n:Dot(sample.n) > 0.3 then
						n += samples[j].n
					end
				end)
				table.insert(seeds, { key = #seeds + 1, p = sample.p, n = n.Unit, rides = if piece.follow then piece.follow[face[best]] else nil, deep = deep, size = size,
					bare = random:NextNumber() < look.bare[1] + (look.bare[2] - look.bare[1]) * deep ^ 1.5 })
				addSeed(sample.p, #seeds)
			end
		end
	end

	-- (small chunks go wherever none is near)
	local fill = look.fill
	local keys = #seeds
	local function refill(fill: number)
		for _, i in ipairs(order) do
			local sample = samples[i]
			if outside[i] and math.abs(sample.n:Dot(frame.down)) <= 0.72
				and not (under and sample.p.Y > under[1] - clear and sample.p.Y < under[2] + clear) then
				local free = true
				nearSeed(sample.p, look.spacing * 1.35, function(j)
					if (seeds[j].p - sample.p).Magnitude < look.spacing * 0.92 * (seeds[j].size + fill) / 2 then
						free = false
					end
				end)
				if free then
					local face = faces[sample.f]
					local w = { 1 - sample.u - sample.v, sample.u, sample.v }
					local best = if w[1] >= w[2] and w[1] >= w[3] then 1 elseif w[2] >= w[3] then 2 else 3
					keys += 1
					table.insert(seeds, { p = sample.p, n = sample.n, rides = if piece.follow then piece.follow[face[best]] else nil,
						deep = depth(sample.p), size = fill, bare = false, key = keys })
					addSeed(sample.p, #seeds)
				end
			end
		end
	end
	if fill then
		refill(fill)
	end

	-- ...and its shape: the ground nearer to it than to any other chunk, broken at the corners.
	-- (nil: too small or too thin to be a chunk)
	local function shapeOf(s: number, random: Random): ({ Vector2 }?, number, Vector3, Vector3, Vector3)
		local seedAt = seeds[s]
		local n = seedAt.n
		local x = (if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis):Cross(n).Unit
		local y = n:Cross(x)
		local corners: { Vector2 } = {}
		local sides, spin = random:NextInteger(5, 7), random:NextNumber() * 6.28
		for k = 1, sides do
			local a = spin + k / sides * 2 * math.pi
			local r = look.spacing * seedAt.size * (0.80 + 0.22 * random:NextNumber())
			if look.reach then
				-- (a big one keeps its size: with no neighbour to stop it, at a strap's top, it grew into a spike)
				r = math.max(r, math.min(r * look.reach, look.spacing * 0.95))
				r = math.min(r, look.spacing * 1.05)
			end
			table.insert(corners, Vector2.new(math.cos(a), math.sin(a)) * r)
		end
		local gap = (look.gap[1] + (look.gap[2] - look.gap[1]) * seedAt.deep) * (0.6 + 0.8 * random:NextNumber())
		nearSeed(seedAt.p, look.spacing * 1.9, function(j)
			local other = seeds[j]
			if j == s or #corners < 3 or other.n:Dot(n) < 0.1 then
				return
			end
			local d = other.p - seedAt.p
			local flat = Vector2.new(d:Dot(x), d:Dot(y))
			if flat.Magnitude < 1e-3 then
				return
			end
			local way, limit = flat.Unit, flat.Magnitude * seedAt.size / (seedAt.size + other.size) - gap / 2
			local cut: { Vector2 } = {}
			for k, a in ipairs(corners) do
				local b = corners[k % #corners + 1]
				local da, db = a:Dot(way) - limit, b:Dot(way) - limit
				if da <= 0 then
					table.insert(cut, a)
				end
				if (da < 0 and db > 0) or (da > 0 and db < 0) then
					table.insert(cut, a:Lerp(b, da / (da - db)))
				end
			end
			corners = cut
		end)
		if under then
			-- (cut straight along the edge of the piece worn over it)
			local above = seedAt.p.Y >= under[2]
			local edgeAt = if above then under[2] - seedAt.p.Y else seedAt.p.Y - under[1]
			local cut: { Vector2 } = {}
			for k, a in ipairs(corners) do
				local b = corners[k % #corners + 1]
				local ha, hb = x.Y * a.X + y.Y * a.Y, x.Y * b.X + y.Y * b.Y
				local da = if above then edgeAt - ha else ha + edgeAt
				local db = if above then edgeAt - hb else hb + edgeAt
				if da <= 0 then
					table.insert(cut, a)
				end
				if (da < 0 and db > 0) or (da > 0 and db < 0) then
					table.insert(cut, a:Lerp(b, da / (da - db)))
				end
			end
			corners = cut
		end
		-- (corners closer than a chip are one)
		local shape: { Vector2 } = {}
		local size = 0
		for k, a in ipairs(corners) do
			local b = corners[k % #corners + 1]
			if (a - b).Magnitude > look.spacing * 0.13 then
				table.insert(shape, a * (0.93 + 0.09 * random:NextNumber()))
			end
			size += a:Cross(b) / 2
		end
		-- (a corner with nothing under it comes back in until it only just hangs over the edge)
		for k, c in ipairs(shape) do
			local held = 0.3
			for _, share in ipairs({ 1, 0.85, 0.7, 0.55, 0.42 }) do
				local at, found = c * share, false
				nearSample(seedAt.p + x * at.X + y * at.Y, look.spacing * 0.5, function(j)
					local d = samples[j].p - seedAt.p
					if outside[j] and (Vector2.new(d:Dot(x), d:Dot(y)) - at).Magnitude < look.spacing * 0.2
						and (not look.fill or math.abs(d:Dot(n)) < look.spacing * 0.36) then
						found = true
					end
				end)
				if found then
					held = share
					break
				end
			end
			shape[k] = c * (if held < 1 then held + 0.06 else 1)
		end
		-- (what is left must still be a chunk: no splinters)
		local round = 0
		size = 0
		for k, a in ipairs(shape) do
			local b = shape[k % #shape + 1]
			size += a:Cross(b) / 2
			round += (a - b).Magnitude
		end
		if #shape < 3 or size < look.spacing * look.spacing * 0.07 or size < round * round * 0.045 then
			return nil, size, n, x, y
		end
		return shape, size, n, x, y
	end
	-- (with `fill`: a chunk that comes to nothing gives its place back, and smaller ones try it)
	if fill then
		for turnAt = 1, 3 do
			local kept: { Seed } = {}
			for i, seedAt in ipairs(seeds) do
				if shapeOf(i, Random.new(seed + seedAt.key)) then
					table.insert(kept, seedAt)
				end
			end
			if #kept == #seeds then
				break
			end
			seeds = kept
			addSeed, nearSeed = hash(look.spacing)
			for i, seedAt in ipairs(seeds) do
				addSeed(seedAt.p, i)
			end
			refill(fill * (1 - 0.12 * turnAt))
		end
	end
	for s, seedAt in ipairs(seeds) do
		if seedAt.bare then
			continue
		end
		local shape, size, n, x, y = shapeOf(s, if look.fill then Random.new(seed + seedAt.key) else random)
		if not shape then
			continue
		end
		local tall = look.height[1] + (look.height[2] - look.height[1]) * random:NextNumber() ^ 1.4
		tall *= math.clamp(math.sqrt(size) / (look.spacing * 0.8), 0.6, 1.15)
		-- the ground under each corner (the nearest spot of the surface below it)
		local tilt = Vector2.new(random:NextNumber() - 0.5, random:NextNumber() - 0.5) * 0.22
		local ground = table.create(#shape, 0)
		for k, c in ipairs(shape) do
			local at = seedAt.p + x * c.X + y * c.Y
			local nearest = look.spacing * 0.3
			nearSample(at, look.spacing * 0.35, function(j)
				local d = samples[j].p - seedAt.p
				local away = (Vector2.new(d:Dot(x), d:Dot(y)) - c).Magnitude
				if outside[j] and away < nearest and samples[j].n:Dot(n) > 0.1 then
					nearest = away
					ground[k] = math.clamp(d:Dot(n), -0.35 * look.spacing, 0.2 * look.spacing)
				end
			end)
		end
		local lift = look.lumps * 0.5
		local function up(c: Vector2, h: number): Vector3
			return seedAt.p + x * c.X + y * c.Y + n * h
		end
		local bevel = 0.74 + 0.1 * random:NextNumber()
		local topAt: { Vector3 } = {}
		local rimAt: { Vector3 } = {}
		local footAt: { Vector3 } = {}
		for k, c in ipairs(shape) do
			local slope = c:Dot(tilt)
			topAt[k] = up(c * bevel, ground[k] * bevel * bevel + lift + tall + slope)
			rimAt[k] = up(c, ground[k] + lift + tall * 0.62 + slope)
			footAt[k] = up(c * 1.04, ground[k] - 0.05)
		end
		-- the top: a fan from a raised middle
		local shift = Vector2.new(random:NextNumber(), random:NextNumber()) * Vector2.new(4, 1) + Vector2.new(0, 0.5)
		local mid = Vector3.zero
		for _, t in ipairs(topAt) do
			mid += t
		end
		mid = mid / #topAt + n * tall * 0.10 * random:NextNumber()
		if look.closed then
			-- (on a round place, a seat or a kneecap, the corners lie lower than the middle: flat across them, the round came
			--  up through the chunk and only its tips showed. So it is domed: its middle stands as tall over its own ground)
			local short = lift + tall - (mid - seedAt.p):Dot(n)
			if short > 0 then
				mid += n * short
			end
		end
		local rides = seedAt.rides
		local function rock(p: Vector3): (number, number)
			local d = p - seedAt.p
			return d:Dot(x) + shift.X, d:Dot(y) + shift.Y
		end
		local mx, my = rock(mid)
		-- (rock sides: the picture carries on outward, down the side)
		local function side(k: number): (number, number)
			local out = shape[k].Unit * 0.09
			local fx, fy = rock(footAt[k])
			return fx + out.X, fy + out.Y
		end
		local small = seedAt.size < 0.8
		for k in ipairs(shape) do
			local k2 = k % #shape + 1
			local ax, ay = rock(topAt[k])
			local bx, by = rock(topAt[k2])
			-- (own points for every face: flat, hard-edged rock)
			triangle(point(mid, rides), point(topAt[k], rides), point(topAt[k2], rides), { "Rock", mx, my, ax, ay, bx, by })
			if small then
				-- (a chip: straight from its top down to its foot)
				local a, b, c, d = point(topAt[k], rides), point(footAt[k], rides), point(footAt[k2], rides), point(topAt[k2], rides)
				if look.closed then
					local fx, fy = side(k)
					local gx, gy = side(k2)
					triangle(a, b, c, { "Rock", ax, ay, fx, fy, gx, gy })
					triangle(a, c, d, { "Rock", ax, ay, gx, gy, bx, by })
				else
					triangle(a, b, c, { "Heat", 0.06, 0, 0.6, 0, 0.6, 0 })
					triangle(a, c, d, { "Heat", 0.06, 0, 0.6, 0, 0.06, 0 })
				end
				continue
			end
			local a, b, c, d = point(topAt[k], rides), point(rimAt[k], rides), point(rimAt[k2], rides), point(topAt[k2], rides)
			local cx, cy = rock(rimAt[k])
			local ex, ey = rock(rimAt[k2])
			triangle(a, b, c, { "Rock", ax, ay, cx, cy, ex, ey })
			triangle(a, c, d, { "Rock", ax, ay, ex, ey, bx, by })
			local e, g, h, i2 = point(rimAt[k], rides), point(footAt[k], rides), point(footAt[k2], rides), point(rimAt[k2], rides)
			if look.closed then
				local fx, fy = side(k)
				local gx, gy = side(k2)
				triangle(e, g, h, { "Rock", cx, cy, fx, fy, gx, gy })
				triangle(e, h, i2, { "Rock", cx, cy, gx, gy, ex, ey })
			else
				triangle(e, g, h, { "Heat", 0.10, 0, 0.62, 0, 0.62, 0 })
				triangle(e, h, i2, { "Heat", 0.10, 0, 0.62, 0, 0.10, 0 })
			end
		end
		if look.closed then
			-- (Roblox draws a face from one side only: without this a chunk over an edge showed as a thin green hook)
			local first = point(footAt[1], rides)
			local ox, oy = rock(footAt[1])
			for k = 2, #shape - 1 do
				local fx, fy = rock(footAt[k + 1])
				local gx, gy = rock(footAt[k])
				triangle(first, point(footAt[k + 1], rides), point(footAt[k], rides), { "Rock", ox, oy, fx, fy, gx, gy })
			end
		end
	end

	-- THE SLABS: one ring of thick cast plates round the piece, melt glowing in the seams and at both edges.
	if look.slabs then
		local ring: { { Sample } } = {}
		local around = 0
		local STEPS = 180
		for i, sample in ipairs(samples) do
			if outside[i] then
				local t = math.floor((turn(sample.p) % 1) * STEPS) + 1
				ring[t] = ring[t] or {}
				table.insert(ring[t], sample)
			end
		end
		-- (its line round the body, a point every two degrees, evened out; and how far up and down it goes there)
		local line: { Vector3 } = {}
		local half: { number } = {}
		for t = 1, STEPS do
			local lo, hi, sum, n = math.huge, -math.huge, 0, 0
			for d = -4, 4 do
				for _, sample in ipairs(ring[(t - 1 + d) % STEPS + 1] or {}) do
					local r = sample.p - frame.at
					local s = r:Dot(frame.down)
					lo, hi = math.min(lo, s), math.max(hi, s)
					sum += (r - frame.down * s).Magnitude
					n += 1
				end
			end
			if n == 0 then
				line[t], half[t] = line[t - 1] or frame.at, 0
			else
				local a = (0.25 - (t - 0.5) / STEPS) * 2 * math.pi
				line[t] = frame.at + (frame.front * math.cos(a) + frame.outer * math.sin(a)) * (sum / n) + frame.down * (lo + hi) / 2
				half[t] = (hi - lo) / 2
			end
		end
		for t = 1, STEPS do
			around += (line[t % STEPS + 1] - line[t]).Magnitude
		end
		-- (not where the lever is)
		local metal: { Vector3 } = {}
		for _, face in ipairs(faces) do
			if look.keep and look.keep[face[4]] then
				table.insert(metal, (P[face[1]] + P[face[2]] + P[face[3]]) / 3)
			end
		end
		-- (the lever's own stretch of the ring, from its middle: the slabs fill the rest)
		local free0, free1 = 0, 1
		if #metal > 0 then
			local mid = Vector3.zero
			for _, m in ipairs(metal) do
				mid += m
			end
			local middle = turn(mid / #metal)
			local least, most = 0, 0
			for _, m in ipairs(metal) do
				local off = turn(m) - middle
				off -= math.round(off)
				least, most = math.min(least, off), math.max(most, off)
			end
			free0, free1 = middle + most + 0.03 / around, middle + least + 1 - 0.03 / around
		end
		local slabs = math.max(6, math.round(around * (free1 - free0) / look.slabs))
		local function on(share: number): (Vector3, Vector3, number)
			local f = (share % 1) * STEPS
			local t = math.floor(f)
			local a, b = line[t % STEPS + 1], line[(t + 1) % STEPS + 1]
			local p = a:Lerp(b, f - t)
			local wayOut = p - frame.at
			return p, (wayOut - frame.down * wayOut:Dot(frame.down)).Unit, half[t % STEPS + 1]
		end
		for k = 1, slabs do
			local from = free0 + (k - 1) / slabs * (free1 - free0) + look.gap[1] / 2 / around
			local to = free0 + k / slabs * (free1 - free0) - look.gap[1] / 2 / around
			local tall = look.height[1] + (look.height[2] - look.height[1]) * random:NextNumber()
			local shift = Vector2.new(random:NextNumber() * 4, 0.9 + 0.3 * random:NextNumber())
			-- three uprights (left, middle, right), so a slab bends round the waist; each corner chipped a little
			local uprights = {}
			for u = 0, 2 do
				local p, away, h = on(from + (to - from) * u / 2)
				h -= look.gap[2]
				local top, foot = h * (0.90 + 0.12 * random:NextNumber()), h * (0.90 + 0.12 * random:NextNumber())
				local inset = if u == 1 then 0 else 0.035
				local side = frame.down:Cross(away) * (if u == 0 then 1 else -1) * inset
				if side:Dot(on(from + (to - from) / 2) - p) < 0 then
					side = -side
				end
				uprights[u + 1] = {
					p - frame.down * top - away * 0.03, p - frame.down * (top - 0.015) + away * tall * 0.6,
					p - frame.down * (top - 0.055) + away * tall + side, p + frame.down * (foot - 0.055) + away * tall + side,
					p + frame.down * (foot - 0.015) + away * tall * 0.6, p + frame.down * foot - away * 0.03,
				}
			end
			local origin = uprights[2][3]
			local across = (uprights[3][3] - uprights[1][3]).Unit
			local function face4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, heat: { number }?)
				-- (turned to face away from the slab's own middle)
				local out4 = (a + b + c + d) / 4 - (uprights[2][1] + uprights[2][6]) / 2
				if (b - a):Cross(c - a):Dot(out4) < 0 then
					a, b, c, d = d, c, b, a
					if heat then
						heat = { heat[4], heat[3], heat[2], heat[1] }
					end
				end
				local ids = { point(a, nil), point(b, nil), point(c, nil), point(d, nil) }
				local uv: { number } = {}
				for i, p in ipairs({ a, b, c, d }) do
					if heat then
						table.insert(uv, heat[i])
						table.insert(uv, 0)
					else
						table.insert(uv, (p - origin):Dot(across) + shift.X)
						table.insert(uv, (p - origin):Dot(frame.down) + shift.Y)
					end
				end
				local kind = if heat then "Heat" else "Rock"
				triangle(ids[1], ids[2], ids[3], { kind, uv[1], uv[2], uv[3], uv[4], uv[5], uv[6] })
				triangle(ids[1], ids[3], ids[4], { kind, uv[1], uv[2], uv[5], uv[6], uv[7], uv[8] })
			end
			for u = 1, 2 do
				local a, b = uprights[u], uprights[u + 1]
				for r = 1, 5 do
					local hot = if r == 1 then { 0.62, 0.62, 0.1, 0.1 } elseif r == 5 then { 0.1, 0.1, 0.62, 0.62 } else nil
					face4(a[r], b[r], b[r + 1], a[r + 1], hot)
				end
			end
			for _, u in ipairs({ 1, 3 }) do
				local e = uprights[u]
				face4(e[1], e[2], e[5], e[6], { 0.62, 0.12, 0.12, 0.62 })
				face4(e[2], e[3], e[4], e[5], nil)
			end
		end
	end

	-- THE DRIPS: from spots with nothing of the piece below them.
	local hung: { Vector3 } = {}
	local step = 1 / math.max(look.drips, 1e-3)
	for i, sample in ipairs(samples) do
		if look.drips <= 0 or not outside[i] then
			continue
		end
		if look.middleClear and math.abs((sample.p - frame.at):Dot(frame.outer)) < look.middleClear then
			continue
		end
		local edge = true
		for reach = 0.12, 0.48, 0.12 do
			nearSample(sample.p + frame.down * reach, 0.1, function(j)
				local d = samples[j].p - sample.p
				if d:Dot(frame.down) > 0.06 and (d - frame.down * d:Dot(frame.down)).Magnitude < 0.12 then
					edge = false
				end
			end)
		end
		if edge then
			for _, other in ipairs(hung) do
				if (other - sample.p).Magnitude < step * (0.6 + 0.8 * random:NextNumber()) then
					edge = false
					break
				end
			end
		end
		if edge then
			table.insert(hung, sample.p)
			local face = faces[sample.f]
			local rides = if piece.follow then piece.follow[face[1]] else nil
			local long = look.dripLength[1] + (look.dripLength[2] - look.dripLength[1]) * random:NextNumber() ^ 1.7
			local wide = 0.030 + 0.022 * random:NextNumber()
			local root = sample.p + frame.down * droop(sample.p)
			local down, away = frame.down, sample.n - frame.down * sample.n:Dot(frame.down)
			away = if away.Magnitude > 0.05 then away.Unit else frame.front
			local across = down:Cross(away)
			local rings = {}
			for r, at in ipairs({ { -0.12, 2.2 }, { 0.0, 1.7 }, { 0.35 * long, 0.8 }, { long * 0.75, 0.95 }, { long * 0.95, 0.65 } }) do
				local ring = {}
				for k = 1, 5 do
					local a = k / 5 * 2 * math.pi
					ring[k] = point(root + down * at[1] + away * (0.02 + math.sin(a) * wide * at[2] * (if r == 1 then 0.4 else 1))
						+ across * math.cos(a) * wide * at[2], rides)
				end
				rings[r] = ring
			end
			local tip = point(root + down * long * 1.08 + away * 0.02, rides)
			local warm = { 0.44, 0.46, 0.50, 0.56, 0.60 }
			for r = 1, 4 do
				for k = 1, 5 do
					local k2 = k % 5 + 1
					local h1, h2 = warm[r], warm[r + 1]
					triangle(rings[r][k], rings[r + 1][k], rings[r + 1][k2], { "Heat", h1, 0, h2, 0, h2, 0 })
					triangle(rings[r][k], rings[r + 1][k2], rings[r][k2], { "Heat", h1, 0, h2, 0, h1, 0 })
				end
			end
			for k = 1, 5 do
				triangle(rings[5][k], tip, rings[5][k % 5 + 1], { "Heat", 0.60, 0, 0.62, 0, 0.60, 0 })
			end
		end
	end

	return { points = points, faces = out, colours = { "Lava" }, follow = if piece.follow then follow else nil, on = piece.on }, reads
end

return MuscleCrust
