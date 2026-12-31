--!strict
--[[
	MuscleGear: worn gear for the muscle body, built at run time as bendable meshes (GAME_DESIGN §38.2: muscle bodies
	only; the method and what was tried are in art/scripts/muscle_singlet_fit_01.py and muscle_belt_fit_01.py).

	The muscle body has no fixed builds: its shape runs with the weight class, the three lift levels and fat. So a
	garment cannot be an uploaded mesh per build as the cartoon gear was. It arrives here as DATA fitted to one body
	(art/scripts/export_muscle_gear.py: points, triangles with a colour each, and what every point rides on) and is
	built into ONE MeshPart with its colours on its points.

	STIFF GEAR (the belt) rides on one body piece: it is welded there.

	CLOTH (the singlet) rides on several: each of its points follows one or two JOINTS. A joint is a Bone inside a
	body piece, named as the garment's data names it:
	  * a body piece's own joint (LowerTorso, LeftUpperLeg, ...) sits at the piece's middle and turns with the piece;
	  * a HELPER joint (LeftHipHalf, RightHipHalf) sits in one piece at a given point and is turned by the client
	    every frame to HALF the turn another piece has made against it (src/client/World/MuscleGearJoints.luau). The
	    seat of the singlet rides on the hips, the top of each leg passes through the helper to the thigh, and a
	    hidden under-layer rides on the helper: that is what keeps the seat one smooth shape when the hips bend.

	Nothing here decides who wears what, and nothing is saved: the caller passes the body's rest places
	(MuscleBody.templatesFor(...).rest) and the colours. Needs the experience's "Allow Mesh / Image APIs".
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local MuscleGear = {}

export type Piece = {
	points: { number }, -- x, y, z, ... in the body's rest frame (Roblox axes, studs, y from the floor)
	faces: { number }, -- a, b, c, colour, ... (0-based points, 0-based index into `colours`)
	colours: { string },
	follow: { { number } }?, -- per point: joint, share, joint, share ... (0-based index into the set's `joints`)
	on: string?, -- a stiff piece: the body piece it is welded to
}
-- (`push`, a KNEECAP helper: as well as half the turn, it moves the cloth on it forward along the half-turned front,
--  by push x a share of the bend that rises from pushFrom to pushTo radians: MuscleGearJoints, MuscleGearLimbs.knee)
-- (`share`: how much of the turn it takes, 0.5 when nil: knee sleeves add quarter and three-quarter helpers)
export type Helper = { ["in"]: string, half_of: string, at: { number }, push: { number }?, pushFrom: number?, pushTo: number?,
	share: number?,
	-- (a hanging joint, a coat's skirt: not turned with a body piece but swung by every screen, client World/CoatSway)
	sway: { level: number, x: number, z: number, long: number }? }
export type Palette = { [string]: Color3 }

local HELPER_TAG = "MuscleGearHelper" -- on every helper's Bone, so each client finds the ones it must turn
local HELPER_OF = "MuscleGearHalfOf" -- attribute on a helper's Bone: the body piece whose turn it halves
local HELPER_PUSH = "MuscleGearPush" -- (a kneecap helper: Vector3 in its piece's frame, and the bend range, Vector2)
local HELPER_PUSH_RANGE = "MuscleGearPushRange"
local HELPER_SHARE = "MuscleGearTurnShare"
local SWAY_TAG = "MuscleGearSway" -- on a hanging joint's Bone (Helper.sway), with its level, the way it hangs out and its length
-- A joint's Bone is NEVER named as its body piece: an animation's poses are applied by name to Bones as well as to the
-- body's own joints, so a Bone called "LeftUpperLeg" inside the thigh was turned a second time on top of the thigh's
-- own turn, and the cloth's legs swung out of the thighs whenever an animation played (Studio, 2026-12-09).
local JOINT_PREFIX = "Gear_"

-- The piece as a MeshPart, and where its middle belongs in the body's rest frame. `joints` are the names the piece's
-- `follow` indexes; `bindAt` gives each one's place in the rest frame.
-- (`mapUV`, a print's picture: called with the mesh once its points exist; returns what sets each triangle's picture
--  places from its three 0-based points. Every other piece passes nil and has no picture.)
function MuscleGear.build(piece: Piece, palette: Palette, joints: { string }?, bindAt: { [string]: Vector3 }?,
	mapUV: ((EditableMesh, any) -> (number, number, number, number, number) -> ())?): (MeshPart?, Vector3)
	local n = #piece.points // 3
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local P = table.create(n, Vector3.zero)
	for i = 1, n do
		local p = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
		P[i] = p
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local centre = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local ids = table.create(n, 0)
	for i = 1, n do
		ids[i] = em:AddVertex(P[i] - centre)
	end
	if piece.follow and joints and bindAt then
		local bones: { [number]: number } = {}
		for j, name in ipairs(joints) do
			local at = bindAt[name]
			if at then
				bones[j - 1] = em:AddBone({ Name = JOINT_PREFIX .. name, CFrame = CFrame.new(at - centre), Virtual = false })
			end
		end
		for i = 1, n do
			local row = piece.follow[i]
			local who, share = {}, {}
			for k = 1, #row, 2 do
				local bone = bones[row[k]]
				if bone then
					table.insert(who, bone)
					table.insert(share, row[k + 1])
				end
			end
			if #who > 0 then
				em:SetVertexBones(ids[i], who)
				em:SetVertexBoneWeights(ids[i], share)
			end
		end
	end
	local setUV = if mapUV then mapUV(em, ids) else nil
	local colourIds = table.create(#piece.colours, 0)
	for c, name in ipairs(piece.colours) do
		colourIds[c] = em:AddColor(palette[name] or Color3.new(1, 0, 1), 1)
	end
	local used = table.create(#piece.colours, 0)
	for f = 1, #piece.faces, 4 do
		used[piece.faces[f + 3] + 1] += 1
		local face = em:AddTriangle(ids[piece.faces[f] + 1], ids[piece.faces[f + 1] + 1], ids[piece.faces[f + 2] + 1])
		local c = colourIds[piece.faces[f + 3] + 1]
		em:SetFaceColors(face, { c, c, c })
		if setUV then
			setUV(face, piece.faces[f], piece.faces[f + 1], piece.faces[f + 2], piece.faces[f + 3])
		end
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if result ~= Enum.CreateContentResult.Success then
		em:Destroy()
		warn("[MuscleGear] " .. tostring(result))
		return nil, centre
	end
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	em:Destroy()
	if not ok then
		warn("[MuscleGear] " .. tostring(made))
		return nil, centre
	end
	local part = made :: MeshPart
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	-- (what colour it mostly is, for the simple figure a slow phone shows until this has come: client World/UnderBody)
	local most = 1
	for c, count in ipairs(used) do
		if count > used[most] then
			most = c
		end
	end
	part:SetAttribute("ClothColour", palette[piece.colours[most]])
	return part, centre
end

--[[
	A PRINT on a cloth piece (the TTT singlet's chest picture, GAME_DESIGN §47, user 2026-12-19): a thin copy of the
	piece's own `colourName` triangles on the front of the chest, lifted `lift` studs off the cloth along their normals,
	with the picture mapped flat onto them, so it bends with the cloth (its points keep the cloth's joints).

	`chest` is the body piece it is placed on (its rest CFrame and size: the print's middle sits `drop` x its height
	below the piece's middle, `width` x its width across, tall by the picture's `aspect` = height / width). Only
	triangles wholly inside that box and facing forward are copied, so the picture is never cut by a seam: the picture's
	edges must fade into the cloth's colour (art/scripts/make_ttt_print_01.py). Returns the part and its centre, as build.
]]
export type Print = { image: string, aspect: number, width: number, drop: number, lift: number }
function MuscleGear.buildPrint(piece: Piece, colourName: string, chest: CFrame, chestSize: Vector3, print: Print,
	joints: { string }?, bindAt: { [string]: Vector3 }?): (MeshPart?, Vector3)
	local colourIndex = table.find(piece.colours, colourName)
	if colourIndex == nil then
		return nil, Vector3.zero
	end
	local right, up, front = chest.RightVector, chest.UpVector, chest.LookVector
	local w = chestSize.X * print.width
	local h = w * print.aspect
	local uc, vc = 0, -print.drop * chestSize.Y
	local function pointAt(i: number): Vector3
		return Vector3.new(piece.points[i * 3 + 1], piece.points[i * 3 + 2], piece.points[i * 3 + 3])
	end
	local function uvOf(p: Vector3): Vector2
		local d = p - chest.Position
		-- (seen from the front the lifter's right is the viewer's left: the picture's left edge on the lifter's right)
		return Vector2.new((uc + w / 2 - d:Dot(right)) / w, (vc + h / 2 - d:Dot(up)) / h)
	end
	local function inside(uv: Vector2): boolean
		return uv.X >= 0 and uv.X <= 1 and uv.Y >= 0 and uv.Y <= 1
	end
	-- The triangles to copy (0-based point indices), and each copied point's summed normal.
	local tris: { { number } } = {}
	local normals: { [number]: Vector3 } = {}
	for f = 1, #piece.faces, 4 do
		if piece.faces[f + 3] + 1 == colourIndex then
			local a, b, c = piece.faces[f], piece.faces[f + 1], piece.faces[f + 2]
			local pa, pb, pc = pointAt(a), pointAt(b), pointAt(c)
			local n = (pb - pa):Cross(pc - pa)
			if n.Magnitude > 1e-9 then
				n = n.Unit
				-- (the cloth's triangles wind either way: face it outward, away from the chest's middle line)
				local mid = (pa + pb + pc) / 3
				if n:Dot(mid - chest.Position) < 0 and n:Dot(front) < 0 then
					n = -n
				end
				if n:Dot(front) > 0.35 and inside(uvOf(pa)) and inside(uvOf(pb)) and inside(uvOf(pc)) then
					table.insert(tris, { a, b, c })
					for _, i in ipairs({ a, b, c }) do
						normals[i] = (normals[i] or Vector3.zero) + n
					end
				end
			end
		end
	end
	if #tris == 0 then
		return nil, Vector3.zero
	end
	-- The copied points, lifted off the cloth, with their old index -> new index.
	local order: { number } = {}
	for i in pairs(normals) do
		table.insert(order, i)
	end
	table.sort(order)
	local points: { number } = {}
	local follow: { { number } } = {}
	local remap: { [number]: number } = {}
	for k, i in ipairs(order) do
		remap[i] = k - 1
		local p = pointAt(i) + normals[i].Unit * print.lift
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		follow[k] = if piece.follow then piece.follow[i + 1] else nil :: any
	end
	local faces: { number } = {}
	for _, t in ipairs(tris) do
		table.insert(faces, remap[t[1]])
		table.insert(faces, remap[t[2]])
		table.insert(faces, remap[t[3]])
		table.insert(faces, 0)
	end
	local copy: Piece = { points = points, faces = faces, colours = { "Print" },
		follow = if piece.follow then follow else nil }
	local part, centre = MuscleGear.build(copy, { Print = Color3.new(1, 1, 1) }, joints, bindAt, function(em, vertexOf)
		-- the picture: each copied point's place in the print box
		local uvIds: { [number]: number } = {}
		for k, i in ipairs(order) do
			uvIds[k - 1] = em:AddUV(uvOf(pointAt(i)))
		end
		return function(face: number, a: number, b: number, c: number)
			em:SetFaceUVs(face, { uvIds[a], uvIds[b], uvIds[c] })
		end
	end)
	if part then
		part.Name = "MusclePrint"
		part.TextureContent = Content.fromUri(print.image)
	end
	return part, centre
end

--[[
	AN ALL-OVER PRINT (the TTT singlet, user 2026-12-19: "the design all around like the whole thing recolored"): the
	picture wrapped round the whole cloth, as on a printed hoodie. Returns `mapUV` for build: every triangle of a
	`printed` colour (build it with those colours WHITE, so the picture shows true) gets its place in the texture by its
	angle round the chest's middle line and its height:
	  * triangles whose middle faces forward (within 90 degrees) read the texture's FRONT panel (`front` = u from, u to),
	    the lifter's right at the panel's left as seen from the front;
	  * the rest read its BACK panel (`back`), the lifter's right at the panel's right as seen from behind;
	  * height runs from the cloth's top (v 0) to its bottom (v 1).
	A triangle across a side seam is read wholly on its middle's side (its corners clamped to the seam), so no
	triangle stretches across the texture. Triangles of other colours (the trims) read `plain`, a white spot: they keep
	their own colour. art/scripts/make_ttt_print_02.py makes such a texture.
]]
export type Wrap = { image: string, front: { number }, back: { number }, plain: { number } }
function MuscleGear.wrapUV(piece: Piece, chest: CFrame, printed: { [string]: boolean }, wrap: Wrap)
	: (EditableMesh, any) -> (number, number, number, number, number) -> ()
	local right, front = chest.RightVector, chest.LookVector
	local axis = chest.Position
	local yTop, yBottom = -math.huge, math.huge
	for i = 2, #piece.points, 3 do
		yTop = math.max(yTop, piece.points[i])
		yBottom = math.min(yBottom, piece.points[i])
	end
	local height = math.max(yTop - yBottom, 1e-3)
	local function pointAt(i: number): Vector3
		return Vector3.new(piece.points[i * 3 + 1], piece.points[i * 3 + 2], piece.points[i * 3 + 3])
	end
	local function angle(p: Vector3): number
		local d = p - axis
		return math.atan2(d:Dot(right), d:Dot(front))
	end
	local half = math.pi / 2
	return function(em: EditableMesh, _ids: any)
		local plain = em:AddUV(Vector2.new(wrap.plain[1], wrap.plain[2]))
		return function(face: number, a: number, b: number, c: number, colour: number)
			if not printed[piece.colours[colour + 1]] then
				em:SetFaceUVs(face, { plain, plain, plain })
				return
			end
			local pa, pb, pc = pointAt(a), pointAt(b), pointAt(c)
			local onFront = math.abs(angle((pa + pb + pc) / 3)) <= half
			local uvs = {}
			for _, p in ipairs({ pa, pb, pc }) do
				local t = angle(p)
				local u
				if onFront then
					t = math.clamp(t, -half, half)
					u = 0.5 - t / math.pi
					u = wrap.front[1] + u * (wrap.front[2] - wrap.front[1])
				else
					if math.abs(t) < half then
						t = if t >= 0 then half else -half
					end
					local phi = if t > 0 then t - math.pi else t + math.pi
					u = 0.5 - phi / math.pi
					u = wrap.back[1] + u * (wrap.back[2] - wrap.back[1])
				end
				local v = math.clamp((yTop - p.Y) / height, 0, 1)
				table.insert(uvs, em:AddUV(Vector2.new(u, v)))
			end
			em:SetFaceUVs(face, uvs)
		end
	end
end

-- A joint (Bone) called `name` in `body`'s piece `inPiece`, `offset` from the piece's middle; made once per body.
-- (one already there in another place is replaced: a body that grows in place, LifterBodyService.regrow, keeps the
--  old body's joints on its new pieces, and cloth bound to them bent about the old knee: torn knee sleeves, Studio
--  2026-12-14. Replaced, not moved, so MuscleGearJoints on the clients picks up the new place of a helper)
local function jointIn(body: Model, inPiece: string, name: string, offset: Vector3): Bone?
	local piece = body:FindFirstChild(inPiece)
	if not (piece and piece:IsA("BasePart")) then
		return nil
	end
	local bone = piece:FindFirstChild(name)
	if bone and bone:IsA("Bone") then
		if (bone.CFrame.Position - offset).Magnitude < 1e-4 then
			return bone
		end
		bone:Destroy()
	end
	local made = Instance.new("Bone")
	made.Name = name
	made.CFrame = CFrame.new(offset)
	made.Parent = piece
	return made
end

--[[
	Puts a built piece on `body` (a character or figure made of muscle pieces). `centre` is from build; `rest` is the
	body's rest places (piece name -> CFrame); `anchor` is the body piece the part is welded to (a stiff piece's `on`;
	for cloth the LowerTorso: the weld only carries the part along, its points follow their joints).
]]
function MuscleGear.attach(body: Model, part: MeshPart, centre: Vector3, rest: { [string]: CFrame }, anchor: string,
	joints: { string }?, helpers: { [string]: Helper }?): boolean
	local onto = body:FindFirstChild(anchor)
	local ontoRest = rest[anchor]
	if not (onto and onto:IsA("BasePart") and ontoRest) then
		return false
	end
	for _, name in ipairs(joints or {}) do
		local helper = if helpers then helpers[name] else nil
		if helper then
			local home = rest[helper["in"]]
			if home then
				local at = Vector3.new(helper.at[1], helper.at[2], helper.at[3])
				local bone = jointIn(body, helper["in"], JOINT_PREFIX .. name, at - home.Position)
				local sway = helper.sway
				if bone and sway then
					bone:SetAttribute("SwayLevel", sway.level)
					bone:SetAttribute("SwayOut", Vector3.new(sway.x, 0, sway.z))
					bone:SetAttribute("SwayLong", sway.long)
					CollectionService:AddTag(bone, SWAY_TAG)
				elseif bone then
					local push = helper.push
					bone:SetAttribute(HELPER_PUSH, if push
						then home:VectorToObjectSpace(Vector3.new(push[1], push[2], push[3])) else nil)
					bone:SetAttribute(HELPER_PUSH_RANGE, if push
						then Vector2.new(helper.pushFrom or 0, helper.pushTo or math.pi) else nil)
					bone:SetAttribute(HELPER_SHARE, helper.share)
					bone:SetAttribute(HELPER_OF, helper.half_of)
					CollectionService:AddTag(bone, HELPER_TAG)
				end
			end
		else
			jointIn(body, name, JOINT_PREFIX .. name, Vector3.zero)
		end
	end
	part.CFrame = onto.CFrame * ontoRest:Inverse() * CFrame.new(centre)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = onto
	weld.Part1 = part
	weld.Parent = part
	part.Parent = body
	return true
end

-- Where each of `joints` sits in the rest frame: a body piece's joint at its piece's middle, a helper at its point.
function MuscleGear.bindPlaces(joints: { string }, rest: { [string]: CFrame }, helpers: { [string]: Helper }?): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {}
	for _, name in ipairs(joints) do
		local helper = if helpers then helpers[name] else nil
		if helper then
			out[name] = Vector3.new(helper.at[1], helper.at[2], helper.at[3])
		elseif rest[name] then
			out[name] = rest[name].Position
		end
	end
	return out
end

--[[
	Several fitted pieces as ONE piece (joggers, 2026-12-22: the seat and the two long legs are fitted apart and worn as
	one MeshPart, one thing to draw). Points, triangles and colours are put together; each piece's joints are renumbered
	into one list, its helpers gathered. Returns the piece, the joints, the helpers and where each part's points start
	(add it to a part's own 0-based point number).
]]
export type Fit = { piece: Piece, joints: { string }, helpers: { [string]: Helper }? }
function MuscleGear.join(parts: { Fit }): (Piece, { string }, { [string]: Helper }, { number })
	local points: { number }, faces: { number }, colours: { string }, follow: { { number } } = {}, {}, {}, {}
	local joints: { string } = {}
	local helpers: { [string]: Helper } = {}
	local starts: { number } = {}
	local jointAt: { [string]: number } = {}
	for _, part in ipairs(parts) do
		local base = #points // 3
		table.insert(starts, base)
		local jointMap: { [number]: number } = {}
		for j, name in ipairs(part.joints) do
			if jointAt[name] == nil then
				table.insert(joints, name)
				jointAt[name] = #joints - 1
			end
			jointMap[j - 1] = jointAt[name]
		end
		for name, helper in pairs(part.helpers or {}) do
			helpers[name] = helper
		end
		table.move(part.piece.points, 1, #part.piece.points, #points + 1, points)
		for _, row in ipairs(part.piece.follow or {}) do
			local out = table.create(#row, 0)
			for k = 1, #row, 2 do
				out[k], out[k + 1] = jointMap[row[k]], row[k + 1]
			end
			table.insert(follow, out)
		end
		local colourMap: { [number]: number } = {}
		for c, name in ipairs(part.piece.colours) do
			local at = table.find(colours, name)
			if at == nil then
				table.insert(colours, name)
				at = #colours
			end
			colourMap[c - 1] = (at :: number) - 1
		end
		local from = part.piece.faces
		for f = 1, #from, 4 do
			table.insert(faces, from[f] + base)
			table.insert(faces, from[f + 1] + base)
			table.insert(faces, from[f + 2] + base)
			table.insert(faces, colourMap[from[f + 3]])
		end
	end
	return { points = points, faces = faces, colours = colours, follow = follow }, joints, helpers, starts
end

--[[
	Sews two rings of one piece's points together with a band of triangles in `colour`: `rimA` and `rimB` are 0-based
	point numbers, each in order round its ring (either way round; the rings need not have the same number of points).
	The band's triangles face away from the line through the two rings' middles. Both rings must ride the same joint,
	so the band between them never stretches.
]]
function MuscleGear.sew(piece: Piece, rimA: { number }, rimB: { number }, colour: string)
	local nA, nB = #rimA, #rimB
	if nA < 3 or nB < 3 then
		return
	end
	local function at(id: number): Vector3
		return Vector3.new(piece.points[id * 3 + 1], piece.points[id * 3 + 2], piece.points[id * 3 + 3])
	end
	local function middle(rim: { number }): Vector3
		local sum = Vector3.zero
		for _, id in ipairs(rim) do
			sum += at(id)
		end
		return sum / #rim
	end
	local cA, cB = middle(rimA), middle(rimB)
	local axis = cB - cA
	axis = if axis.Magnitude > 1e-6 then axis.Unit else Vector3.yAxis
	-- (which way round each ring runs, seen along the line from A to B)
	local function turning(rim: { number }, c: Vector3): number
		local sum = 0
		for i = 1, #rim do
			sum += (at(rim[i]) - c):Cross(at(rim[i % #rim + 1]) - c):Dot(axis)
		end
		return sum
	end
	local b = rimB
	if (turning(rimA, cA) > 0) ~= (turning(rimB, cB) > 0) then
		b = table.create(nB, 0)
		for i = 1, nB do
			b[i] = rimB[nB + 1 - i]
		end
	end
	-- (start B at its point nearest A's first)
	local first, best = 1, math.huge
	for j = 1, nB do
		local d = (at(b[j]) - at(rimA[1])).Magnitude
		if d < best then
			first, best = j, d
		end
	end
	local colourAt = table.find(piece.colours, colour)
	if colourAt == nil then
		table.insert(piece.colours, colour)
		colourAt = #piece.colours
	end
	local inside = (cA + cB) / 2
	local function triangle(p: number, q: number, r: number)
		local pp, pq, pr = at(p), at(q), at(r)
		local outward = (pq - pp):Cross(pr - pp):Dot((pp + pq + pr) / 3 - inside) >= 0
		table.insert(piece.faces, p)
		table.insert(piece.faces, if outward then q else r)
		table.insert(piece.faces, if outward then r else q)
		table.insert(piece.faces, (colourAt :: number) - 1)
	end
	local function A(i: number): number
		return rimA[i % nA + 1]
	end
	local function B(j: number): number
		return b[(first - 1 + j) % nB + 1]
	end
	-- (a zip: step along whichever ring makes the shorter new edge, until both are once round)
	local i, j = 0, 0
	while i < nA or j < nB do
		local stepA = (at(A(i + 1)) - at(B(j))).Magnitude
		local stepB = (at(A(i)) - at(B(j + 1))).Magnitude
		if j >= nB or (i < nA and stepA <= stepB) then
			triangle(A(i), A(i + 1), B(j))
			i += 1
		else
			triangle(A(i), B(j + 1), B(j))
			j += 1
		end
	end
end

MuscleGear.HelperTag = HELPER_TAG
MuscleGear.HelperOf = HELPER_OF

return MuscleGear
