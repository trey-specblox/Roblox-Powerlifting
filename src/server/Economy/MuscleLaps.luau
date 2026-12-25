--!strict
--[[
	MuscleLaps
	Server / Economy

	Turns a fitted piece of gear into LAYERS OF A MATERIAL in that piece's shape (the Last Ferry set, References/Last Ferry
	Set Design.md): sailcloth wound round a knee, rope coiled round a wrist, planks lapped round a waist, folds of oilcloth.
	MuscleCrust does the same job for loose rock.

	The piece's surface is cut into bands. In each band the surface is raised along a `profile` (share of the band from its
	upper edge, share of `height`), so the lower edge of one turn stands over the top of the next, with a real face under it.
	  * `slant`: whole bands gained once round. 1 = one long strip wound in a spiral; it meets itself, so there is no seam.
	  * `lean`: studs the bands drop for each stud sideways (folds crossing the chest). Not together with `slant`.

	The fit is not changed: nothing goes into the body, and only the outside is raised (a lining, or the inside of a thigh,
	stays where the cloth had it). Every point keeps the cloth's joints, shared out where a triangle is cut.

	PERFORMANCE: made once per body and piece, then copied (MuscleWear), as every skinned piece.
]]

local MuscleCords = require(script.Parent:WaitForChild("MuscleCords"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleLaps = {}

export type Look = {
	band: string, -- the row of the skin's picture it is made of (GearSkinConfig bands)
	width: number, -- how tall one turn is, studs
	height: number, -- how far its lower edge stands off, studs
	profile: { { number } }, -- { share of the band, share of the height }, first at 0, last at 1
	slant: number?,
	lean: number?,
	drop: { [string]: boolean }?, -- the piece's colours left out
	keep: { [string]: boolean }?, -- its colours that stay as they are (a belt's lever)
	calm: number?, -- the folds flatten out over this many studs before every edge of the cloth (neck, armholes, hems)
	from: number?, -- the folds only start this many studs below the piece's top (a singlet's straps stay flat)
	-- or, in place of `width`: this many bands to the piece's whole height, starting `start` (a share of it) from its top;
	-- above that the material is flat (a singlet's straps)
	bands: number?,
	start: number?,
	swap: { at: number, band: string }?, -- from this share of its height down it is made of another band, and level
	cords: MuscleCords.Look?, -- hoops at the bands' edges and cords between them (MuscleCords)
	-- LIGHT, NOT CLOTH (Haruki Senpu's cloak): the picture runs from the edge of the piece inward over `reach` studs (neck,
	-- armholes, hems: the band's top) and a share `side` of it is lost toward the wearer's sides, so the outline burns
	aura: { reach: number, side: number }?,
	-- FLAME POINTS out of every edge (neck, armholes, legs), so it ends in fire and not in a hem: one every `gap` studs, `tall`
	-- and `wide` from-to, blown `up` a little, standing `off` at their tips; round the legs `hem` times as long.
	fringe: { band: string, gap: number, tall: { number }, wide: { number }, up: number, off: number, hem: number }?,
	edge: number?, -- 0..1: how lit the face under each lap is (the lamp strip), or nil for the material itself
}
export type Frame = { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }

type Corner = { p: Vector3, n: Vector3, s: number, u: number, ride: { number }?, key: string, d: number, e: number }

-- Two rows of joint shares, `t` of the way from a to b: the four strongest, adding up to 1.
local function blend(a: { number }?, b: { number }?, t: number): { number }?
	if a == nil or b == nil then
		return a or b
	end
	local sum: { [number]: number } = {}
	for k = 1, #a, 2 do
		sum[a[k]] = (sum[a[k]] or 0) + a[k + 1] * (1 - t)
	end
	for k = 1, #b, 2 do
		sum[b[k]] = (sum[b[k]] or 0) + b[k + 1] * t
	end
	local list: { { number } } = {}
	for joint, share in pairs(sum) do
		if share > 1e-4 then
			table.insert(list, { joint, share })
		end
	end
	table.sort(list, function(x, y)
		return if x[2] == y[2] then x[1] < y[1] else x[2] > y[2]
	end)
	local total, out = 0, {}
	for k = 1, math.min(4, #list) do
		total += list[k][2]
	end
	for k = 1, math.min(4, #list) do
		table.insert(out, list[k][1])
		table.insert(out, list[k][2] / total)
	end
	return out
end

MuscleLaps.blend = blend

-- The new piece, and what each of its triangles reads from the picture (as MuscleCrust.build): { kind, x1, y1, x2, y2, x3, y3 }.
-- Kinds: "Band:<name>" (x = turn round the body, y = share down the band), "Heat" (x = how lit), "Keep:<colour>".
-- `under`: the heights another piece covers (a belt over a singlet): nothing is raised there.
function MuscleLaps.build(piece: MuscleGear.Piece, look: Look, frame: Frame, under: { number }?): (MuscleGear.Piece, { { any } })
	local count = #piece.points // 3
	local P = table.create(count, Vector3.zero)
	local top, bottom = math.huge, -math.huge
	for i = 1, count do
		P[i] = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
		top = math.min(top, (P[i] - frame.at):Dot(frame.down))
		bottom = math.max(bottom, (P[i] - frame.at):Dot(frame.down))
	end
	local function spotKey(p: Vector3): string
		return string.format("%d,%d,%d", math.round(p.X * 500), math.round(p.Y * 500), math.round(p.Z * 500))
	end

	-- every spot's way out, shared by all points in one place, so no lap tears a seam
	local ways: { [string]: Vector3 } = {}
	local sizes: { [string]: number } = {}
	local faces: { { any } } = {}
	for f = 1, #piece.faces, 4 do
		local name = piece.colours[piece.faces[f + 3] + 1]
		if not (look.drop and look.drop[name]) then
			local a, b, c = piece.faces[f] + 1, piece.faces[f + 1] + 1, piece.faces[f + 2] + 1
			local cross = (P[b] - P[a]):Cross(P[c] - P[a])
			if cross.Magnitude > 2e-7 then
				table.insert(faces, { a, b, c, name })
				for _, i in ipairs({ a, b, c }) do
					local key = spotKey(P[i])
					ways[key] = (ways[key] or Vector3.zero) + cross
					sizes[key] = (sizes[key] or 0) + cross.Magnitude
				end
			end
		end
	end

	-- how far out a point may be raised, as a vector: none where the surface looks inward
	local raise = table.create(count, Vector3.zero)
	for i, p in ipairs(P) do
		local way = ways[spotKey(p)]
		if way and way.Magnitude > 1e-6 then
			local radial = p - frame.at
			radial -= frame.down * radial:Dot(frame.down)
			if radial.Magnitude > 1e-4 then
				raise[i] = way.Unit * math.clamp(way.Unit:Dot(radial.Unit) * 2.5, 0, 1)
			end
		end
	end

	local out0 = table.clone(raise) -- (which way is out, for the hoops and cords)

	-- (an edge of the cloth is where it folds back on itself: its faces there look different ways. Raised right up to it,
	--  the straps and hems stood out in spikes, Studio 2026-12-24)
	local calm = look.calm
	if calm then
		local cells: { [string]: { Vector3 } } = {}
		local function cellKey(x: number, y: number, z: number): string
			return string.format("%d,%d,%d", x, y, z)
		end
		local seen: { [string]: boolean } = {}
		for _, p in ipairs(P) do
			local key = spotKey(p)
			if not seen[key] and ways[key] and ways[key].Magnitude < 0.8 * sizes[key] then
				seen[key] = true
				local at = cellKey(p.X // calm, p.Y // calm, p.Z // calm)
				cells[at] = cells[at] or {}
				table.insert(cells[at], p)
			end
		end
		for i, p in ipairs(P) do
			if raise[i] ~= Vector3.zero then
				local nearest = calm
				for x = p.X // calm - 1, p.X // calm + 1 do
					for y = p.Y // calm - 1, p.Y // calm + 1 do
						for z = p.Z // calm - 1, p.Z // calm + 1 do
							for _, q in ipairs(cells[cellKey(x, y, z)] or {}) do
								nearest = math.min(nearest, (q - p).Magnitude)
							end
						end
					end
				end
				local t = nearest / calm
				-- (nor on top of the shoulders, where the straps must lie flat)
				local flat = math.clamp(1.5 - 2 * math.abs(raise[i].Unit:Dot(frame.down)), 0, 1)
				local below = (p - frame.at):Dot(frame.down) - top
				local started = if look.from then math.clamp((below - look.from) / 0.35, 0, 1) else 1
				raise[i] *= t * t * (3 - 2 * t) * flat * started
			end
		end
	end

	-- THE PIECE'S EDGES (neck, armholes, legs): where the cloth folds back on itself, or simply ends
	local rim: { [string]: boolean } = {}
	type Edge = { p: Vector3, on: Vector3, n: Vector3, ride: { number }? } -- (its way on: out of the cloth, along it; its way up: off the body)
	local AROUND = 0.34
	local near: { [string]: { { any } } } = {}
	local function nearKey(p: Vector3, x: number, y: number, z: number): string
		return string.format("%d,%d,%d", p.X // AROUND + x, p.Y // AROUND + y, p.Z // AROUND + z)
	end
	-- (both read off the cloth round it: its last row is rolled in and looks its own way. False: there is cloth on every side)
	local function readCloth(edge: Edge): boolean
		local sum, weight, n = Vector3.zero, 0, Vector3.zero
		for x = -1, 1 do
			for y = -1, 1 do
				for z = -1, 1 do
					for _, one in ipairs(near[nearKey(edge.p, x, y, z)] or {}) do
						if (one[1] - edge.p).Magnitude < AROUND then
							sum += one[1] * one[3]
							weight += one[3]
							n += one[2]
						end
					end
				end
			end
		end
		if weight < 1e-6 or n.Magnitude < 1e-6 then
			return false
		end
		edge.n = n.Unit
		local on = edge.p - sum / weight
		on -= edge.n * on:Dot(edge.n)
		if on.Magnitude < 0.075 then
			return false
		end
		edge.on = on.Unit
		return true
	end
	if look.aura or look.fringe then
		local sides: { [string]: { any } } = {}
		for _, face in ipairs(faces) do
			for k = 1, 3 do
				local x, y = spotKey(P[face[k]]), spotKey(P[face[k % 3 + 1]])
				if x ~= y then
					local key = if x < y then x .. "|" .. y else y .. "|" .. x
					local side = sides[key]
					if side then
						side[1] += 1
					else
						sides[key] = { 1, x, y }
					end
				end
			end
		end
		for _, side in pairs(sides) do
			if side[1] == 1 then
				rim[side[2]], rim[side[3]] = true, true
			end
		end
		for key, way in pairs(ways) do
			if way.Magnitude < 0.8 * sizes[key] then
				rim[key] = true
			end
		end
		for _, face in ipairs(faces) do
			local a = P[face[1]]
			local middle = (a + P[face[2]] + P[face[3]]) / 3
			local cross = (P[face[2]] - a):Cross(P[face[3]] - a)
			local off = middle - frame.at
			-- (the outside only; from the middle of the chest, so it holds on top of the shoulders too)
			if cross:Dot(off - frame.down * math.max(0, off:Dot(frame.down))) > 0 then
				local key = nearKey(middle, 0, 0, 0)
				near[key] = near[key] or {}
				table.insert(near[key], { middle, cross, cross.Magnitude })
			end
		end
		-- (a seam in the middle of the cloth is no edge)
		local asked: { [string]: boolean } = {}
		for _, p in ipairs(P) do
			local key = spotKey(p)
			if rim[key] and not asked[key] then
				asked[key] = true
				if not readCloth({ p = p, on = Vector3.zero, n = Vector3.zero, ride = nil }) then
					rim[key] = nil :: any
				end
			end
		end
	end

	local inner: { number }? = nil
	local aura = look.aura
	if aura then
		-- (how far every point is from the nearest edge of the cloth, over the reach)
		local reach = aura.reach
		local cells: { [string]: { Vector3 } } = {}
		local seen: { [string]: boolean } = {}
		local function cellKey(x: number, y: number, z: number): string
			return string.format("%d,%d,%d", x, y, z)
		end
		for _, p in ipairs(P) do
			local key = spotKey(p)
			if not seen[key] and rim[key] then
				seen[key] = true
				local at = cellKey(p.X // reach, p.Y // reach, p.Z // reach)
				cells[at] = cells[at] or {}
				table.insert(cells[at], p)
			end
		end
		local list = table.create(count, 1)
		for i, p in ipairs(P) do
			local nearest = reach
			for x = p.X // reach - 1, p.X // reach + 1 do
				for y = p.Y // reach - 1, p.Y // reach + 1 do
					for z = p.Z // reach - 1, p.Z // reach + 1 do
						for _, q in ipairs(cells[cellKey(x, y, z)] or {}) do
							nearest = math.min(nearest, (q - p).Magnitude)
						end
					end
				end
			end
			-- (the piece's own top and bottom are edges too: a sleeve has no fold there)
			local deepAt = (p - frame.at):Dot(frame.down)
			nearest = math.min(nearest, deepAt - top, bottom - deepAt)
			local flat = p - frame.at
			flat -= frame.down * flat:Dot(frame.down)
			local side = if flat.Magnitude > 1e-3 then math.abs(flat.Unit:Dot(frame.outer)) else 0
			list[i] = math.clamp(nearest / reach, 0, 1) * (1 - aura.side * side ^ 4)
		end
		inner = list
	end

	local function covered(p: Vector3): boolean
		return under ~= nil and p.Y > under[1] and p.Y < under[2]
	end
	if under and look.cords then
		for i, p in ipairs(P) do
			if covered(p) then
				raise[i] = Vector3.zero
			end
		end
	end

	local slant, lean = look.slant or 0, look.lean or 0
	local width, begin = look.width, 0
	if look.bands then
		begin = (look.start or 0) * (bottom - top)
		width = (bottom - top - begin) / look.bands
	end
	local function turn(p: Vector3): number
		local d = p - frame.at
		return 0.25 - math.atan2(d:Dot(frame.outer), d:Dot(frame.front)) / (2 * math.pi)
	end
	local function bandAt(p: Vector3, u: number): number
		local d = p - frame.at
		return (d:Dot(frame.down) - top - begin + lean * d:Dot(frame.outer)) / width + slant * u
	end
	local profile = look.profile
	local function heightAt(share: number): number
		for k = 2, #profile do
			if share <= profile[k][1] then
				local a, b = profile[k - 1], profile[k]
				return look.height * (a[2] + (b[2] - a[2]) * (share - a[1]) / math.max(b[1] - a[1], 1e-6))
			end
		end
		return look.height * profile[#profile][2]
	end

	-- WOUND BANDS WITH A SWAP (the Gold Gale singlet): cut level round the body at that height, and the bands come down to
	-- the cloth just above it, so no raised edge stands open there.
	local cut = if look.swap and slant ~= 0 then look.swap.at * (bottom - top) else nil
	local function deep(p: Vector3): number
		return (p - frame.at):Dot(frame.down) - top
	end
	if cut then
		for i, p in ipairs(P) do
			raise[i] *= math.clamp((cut - deep(p)) / 0.14, 0, 1)
		end
	end

	local points: { number } = {}
	local follow: { { number } } = {}
	local out: { number } = {}
	local reads: { { any } } = {}
	local made: { [string]: number } = {}
	local function point(key: string, p: Vector3, ride: { number }?): number
		local id = made[key]
		if id == nil then
			table.insert(points, p.X)
			table.insert(points, p.Y)
			table.insert(points, p.Z)
			if piece.follow then
				table.insert(follow, ride or {})
			end
			id = #points // 3 - 1
			made[key] = id
		end
		return id
	end
	local function triangle(a: number, b: number, c: number, read: { any })
		if a ~= b and b ~= c and a ~= c then
			table.insert(out, a)
			table.insert(out, b)
			table.insert(out, c)
			table.insert(out, 0)
			table.insert(reads, read)
		end
	end

	-- the part of a polygon above (`sign` 1) or below (-1) the line `at` (`level`: a height, not a band)
	local function clip(poly: { Corner }, at: number, sign: number, level: boolean?): { Corner }
		local kept: { Corner } = {}
		for k, a in ipairs(poly) do
			local b = poly[k % #poly + 1]
			local as, bs = if level then a.d else a.s, if level then b.d else b.s
			local da, db = (as - at) * sign, (bs - at) * sign
			if da >= 0 then
				table.insert(kept, a)
			end
			if (da > 1e-7 and db < -1e-7) or (da < -1e-7 and db > 1e-7) then
				-- (worked out from the same end whichever way the edge is walked, so neighbours get the very same point)
				local x, y = a, b
				if x.key > y.key then
					x, y = y, x
				end
				local t = if level then (at - x.d) / (y.d - x.d) else (at - x.s) / (y.s - x.s)
				table.insert(kept, { p = x.p:Lerp(y.p, t), n = x.n:Lerp(y.n, t), s = if level then x.s + (y.s - x.s) * t else at, u = x.u + (y.u - x.u) * t,
					ride = blend(x.ride, y.ride, t), key = string.format("(%s|%s@%s%.4f)", x.key, y.key, if level then "d" else "", at), d = x.d + (y.d - x.d) * t, e = x.e + (y.e - x.e) * t })
			end
		end
		return kept
	end

	local bandName = "Band:" .. look.band
	for _, face in ipairs(faces) do
		local name = face[4]
		if look.keep and look.keep[name] then
			local ids = {}
			for k = 1, 3 do
				local i = face[k]
				ids[k] = point("keep" .. i, P[i], if piece.follow then piece.follow[i] else nil)
			end
			triangle(ids[1], ids[2], ids[3], { "Keep:" .. name, 0, 0, 0, 0, 0, 0 })
			continue
		end
		local middle = turn((P[face[1]] + P[face[2]] + P[face[3]]) / 3)
		local poly: { Corner } = {}
		local low, high = math.huge, -math.huge
		for k = 1, 3 do
			local i = face[k]
			local u = turn(P[i])
			u -= math.round(u - middle)
			local s = bandAt(P[i], u)
			low, high = math.min(low, s), math.max(high, s)
			poly[k] = { p = P[i], n = raise[i], s = s, u = u, ride = if piece.follow then piece.follow[i] else nil, key = tostring(i), d = deep(P[i]), e = if inner then inner[i] else 0 }
		end
		if cut then
			local below = clip(poly, cut, 1, true)
			for c = 2, #below - 1 do
				local a, b, d = below[1], below[c], below[c + 1]
				triangle(point(a.key .. "#low", a.p, a.ride), point(b.key .. "#low", b.p, b.ride), point(d.key .. "#low", d.p, d.ride),
					{ "Band:" .. (look.swap :: any).band, a.u, a.d % 1, b.u, a.d % 1 + b.d - a.d, d.u, a.d % 1 + d.d - a.d })
			end
			poly = clip(poly, cut, -1, true)
			if #poly < 3 then
				continue
			end
		end
		for band = math.floor(low), math.floor(high) do
			local other = cut == nil and look.swap ~= nil and (band + 0.5) * width > look.swap.at * (bottom - top)
			local flat = (look.bands ~= nil and band < 0) or other
			local bandName = if other then "Band:" .. (look.swap :: any).band else bandName
			for k = 2, #profile do
				local from, to = band + profile[k - 1][1], band + profile[k][1]
				if to <= low and to < high or from >= high then
					continue
				end
				local part = clip(clip(poly, from, 1), to, -1)
				if #part < 3 then
					continue
				end
				local ids, xs, ys = {}, {}, {}
				for c, corner in ipairs(part) do
					local share = math.clamp(corner.s - band, 0, 1)
					-- (the band's number is in the key: at a lap's edge the two bands' points must not be shared)
					ids[c] = point(string.format("%s#%d", corner.key, band), corner.p + corner.n * (if flat then 0 else heightAt(share)), corner.ride)
					xs[c], ys[c] = corner.u, if inner then corner.e elseif flat then 0.35 + 0.3 * math.abs(share * 2 - 1) else share
				end
				for c = 2, #part - 1 do
					triangle(ids[1], ids[c], ids[c + 1], { bandName, xs[1], ys[1], xs[c], ys[c], xs[c + 1], ys[c + 1] })
				end
				-- the face under the lap: from this turn's lower edge in to where the next turn starts
				if k == #profile then
					for c, a in ipairs(part) do
						local b = part[c % #part + 1]
						if math.abs(a.s - to) < 1e-6 and math.abs(b.s - to) < 1e-6 then
							local h0, h1 = heightAt(1), look.height * profile[1][2]
							local a0, b0, a1, b1 = a.p + a.n * h0, b.p + b.n * h0, a.p + a.n * h1, b.p + b.n * h1
							if (a0 - a1).Magnitude + (b0 - b1).Magnitude < 1e-3 then
								continue
							end
							local tag = string.format("%s~%s#%d", a.key, b.key, band)
							local i0, j0 = point(tag .. "a0", a0, a.ride), point(tag .. "b0", b0, b.ride)
							local i1, j1 = point(tag .. "a1", a1, a.ride), point(tag .. "b1", b1, b.ride)
							local function read(x1: number, y1: number, x2: number, y2: number, x3: number, y3: number): { any }
								if look.edge then
									local lit = look.edge
									return { "Heat", lit * y1, 0, lit * y2, 0, lit * y3, 0 }
								end
								return { bandName, x1, 0.94 + 0.06 * y1, x2, 0.94 + 0.06 * y2, x3, 0.94 + 0.06 * y3 }
							end
							-- (it must look down, along the piece)
							local normal = (b0 - a0):Cross(b1 - a0) + (b1 - a0):Cross(a1 - a0)
							if normal:Dot(frame.down) >= 0 then
								triangle(i0, j0, j1, read(a.u, 0, b.u, 0, b.u, 1))
								triangle(i0, j1, i1, read(a.u, 0, b.u, 1, a.u, 1))
							else
								triangle(i0, j1, j0, read(a.u, 0, b.u, 1, b.u, 0))
								triangle(i0, i1, j1, read(a.u, 0, a.u, 1, b.u, 1))
							end
						end
					end
				end
			end
		end
	end

	if look.cords then
		local outside: { { any } } = {}
		for _, face in ipairs(faces) do
			if not (look.keep and look.keep[face[4]]) then
				local middle = turn((P[face[1]] + P[face[2]] + P[face[3]]) / 3)
				local corners = {}
				-- (the outside only: a corner on an edge belongs to the lining as well, so the face itself is asked)
				local outward = (P[face[2]] - P[face[1]]):Cross(P[face[3]] - P[face[1]]).Unit
				local radial = (P[face[1]] + P[face[2]] + P[face[3]]) / 3 - frame.at
				radial -= frame.down * radial:Dot(frame.down)
				if radial.Magnitude < 1e-4 or outward:Dot(radial.Unit) < 0.12 then
					continue
				end
				for k = 1, 3 do
					local i = face[k]
					local u = turn(P[i])
					u -= math.round(u - middle)
					local s = bandAt(P[i], u)
					corners[k] = { level = s - slant * u, p = P[i], up = raise[i], n = if out0[i].Magnitude > 0.3 then out0[i].Unit else outward,
						s = s, u = u, ride = if piece.follow then piece.follow[i] else nil }
				end
				if #corners == 3 then
					table.insert(outside, corners)
				end
			end
		end
		-- (the hem: the last hoop follows it)
		local hem: { Vector3 } = {}
		local sides: { [string]: { any } } = {}
		for _, face in ipairs(faces) do
			for k = 1, 3 do
				local a, b = P[face[k]], P[face[k % 3 + 1]]
				local x, y = spotKey(a), spotKey(b)
				local key = if x < y then x .. "|" .. y else y .. "|" .. x
				if sides[key] then
					sides[key][1] += 1
				else
					sides[key] = { 1, a, b }
				end
			end
		end
		for _, side in pairs(sides) do
			-- (an open edge belongs to one triangle; higher up the lining has one too)
			if side[1] == 1 and bandAt(side[2], turn(side[2])) > (look.bands or 1) - 0.45 then
				table.insert(hem, side[2])
				table.insert(hem, (side[2] + side[3]) / 2)
			end
		end
		-- (flames stand level round the piece, whichever way its bands run)
		local level: MuscleCords.Surface? = nil
		if slant ~= 0 then
			local flat: { { any } } = {}
			for _, corners in ipairs(outside) do
				local row = {}
				for k, corner in ipairs(corners) do
					row[k] = table.clone(corner)
					row[k].s = corner.level
				end
				table.insert(flat, row)
			end
			level = { hem = hem, faces = flat, first = 0, last = (bottom - top) / width, tall = width, blend = blend,
				height = function(): number
					return look.height
				end, bare = if under then covered else nil } :: any
		end
		MuscleCords.lay(look.cords, { level = level, hem = hem, faces = outside, first = 0, last = look.bands or math.floor((bottom - top) / width), tall = width,
			height = function(s: number): number
				return if s < -1e-6 then 0 else heightAt(s - math.floor(s))
			end,
			blend = blend, bare = if under then covered else nil }, frame.at, frame.down, { point = point, triangle = triangle },
			frame.front, frame.outer)
	end

	local fringe = look.fringe
	if fringe then
		local list: { Edge } = {}
		local taken: { [string]: boolean } = {}
		for i, p in ipairs(P) do
			local key = spotKey(p)
			if rim[key] and not taken[key] and not covered(p) then
				taken[key] = true
				table.insert(list, { p = p, on = Vector3.zero, n = Vector3.zero, ride = if piece.follow then piece.follow[i] else nil })
			end
		end
		-- (always in the same order, whatever the table's: every player builds the same flames)
		table.sort(list, function(a, b)
			if math.abs(a.p.Y - b.p.Y) > 1e-4 then
				return a.p.Y > b.p.Y
			end
			return if math.abs(a.p.X - b.p.X) > 1e-4 then a.p.X > b.p.X else a.p.Z > b.p.Z
		end)
		local random = Random.new(91)
		local chosen: { Edge } = {}
		for _, edge in ipairs(list) do
			local free = true
			for _, other in ipairs(chosen) do
				if (other.p - edge.p).Magnitude < fringe.gap then
					free = false
					break
				end
			end
			if not free or not readCloth(edge) then
				continue
			end
			table.insert(chosen, edge)
			local size = if #chosen % 3 == 0 then random:NextNumber(0.7, 1) else random:NextNumber(0, 0.5)
			local below = deep(edge.p) / (bottom - top)
			local isHem = below > 0.6
			local tall = (fringe.tall[1] + (fringe.tall[2] - fringe.tall[1]) * size) * (if isHem then fringe.hem else 1)
			-- (short up the throat, or they stand in front of the chin)
			tall *= 1 - 0.5 * math.clamp(-edge.on:Dot(frame.down) * 1.6 - 0.4, 0, 1)
			local wide = fringe.wide[1] + (fringe.wide[2] - fringe.wide[1]) * (0.5 * size + 0.5 * random:NextNumber())
			local way = (edge.on - frame.down * (if isHem then 0 else fringe.up)).Unit
			local side = way:Cross(edge.n).Unit
			local n = side:Cross(way).Unit
			local bend = (if #chosen % 4 == 0 then -1 else 1) * tall
			local tag = "fringe" .. #chosen .. "."
			local STEPS = 5
			local before: { number }? = nil
			for k = 0, STEPS do
				local t = k / STEPS
				-- (a flat lick: rooted inside the cloth, as broad as its neighbours' roots, swelling, then blown over to a point)
				local at = edge.p + way * (tall * 1.15 * t - 0.14) + side * bend * (0.34 * t * t - 0.10 * math.sin(math.pi * t)) + n * (0.034 + fringe.off * t ^ 1.6)
				local w = wide * 0.5 * (1 - t) ^ 0.7 * (1 + 0.25 * math.sin(math.pi * t))
				local thick = 0.008
				local ids = if k == STEPS then { point(tag .. "t", at, edge.ride) }
					else { point(tag .. k .. "a", at - side * w - n * 0.012, edge.ride), point(tag .. k .. "b", at + n * thick, edge.ride),
						point(tag .. k .. "c", at + side * w - n * 0.012, edge.ride), point(tag .. k .. "d", at - n * thick, edge.ride) }
				if before then
					local a = before
					-- (the colour goes on from the cloth's own edge, and burns out to deep orange at the point and the sides)
					local x1, x2 = edge.p.X * 0.2 + (k - 1) * 0.03, edge.p.X * 0.2 + k * 0.03
					local band = "Band:" .. fringe.band
					local function lit(step: number, corner: number): number
						return if corner % 2 == 0 then 0.34 * (1 - step / STEPS) + 0.02 else 0.10 * (1 - step / STEPS) + 0.01
					end
					for c = 1, 4 do
						local d = c % 4 + 1
						if #ids == 1 then
							triangle(a[c], a[d], ids[1], { band, x1, lit(k - 1, c), x1, lit(k - 1, d), x2, 0.01 })
						else
							triangle(a[c], a[d], ids[d], { band, x1, lit(k - 1, c), x1, lit(k - 1, d), x2, lit(k, d) })
							triangle(a[c], ids[d], ids[c], { band, x1, lit(k - 1, c), x2, lit(k, d), x2, lit(k, c) })
						end
					end
				end
				before = ids
			end
		end
	end

	return { points = points, faces = out, colours = { "Lava" }, follow = if piece.follow then follow else nil, on = piece.on }, reads
end

return MuscleLaps
