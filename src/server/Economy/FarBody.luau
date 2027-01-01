--!strict
--[[
	FarBody
	Server / Economy

	EVERY DRESSED BODY'S LIGHT TWIN, for looking at from far away (user 2026-12-30: "test a full 40 player server ... phones can
	handle that much load"). A lifter in a full set is about 27 pieces and 80,000 triangles, and every one of them was drawn
	however far off they stood: 40 lifters were 4 million triangles and 1,000 things to draw. Their twin is ONE mesh of a few
	thousand triangles with the same shape, the same colours (read out of the sets' own pictures) and the same joints, so it moves
	exactly as they do.

	The server makes it once their clothes are on and leaves it on the figure, unseen (Transparency 1). Each player's own game
	shows it in place of the pieces for whoever is far from the camera (client World/FarBodies). The head, with its face, and
	whatever cannot be read (hair from the catalog) stay themselves: their names are in the attribute KEEPS.

	HOW: the points of every piece are gathered in cells of CELL studs, each cell becomes one point (its middle, the mean of its
	triangles' directions and colours), and what is left of the triangles is one mesh, each point hung on its own piece's bone
	or on the garment's own bones. Skin under cloth is drawn in a little, so it never comes through.
	Looks only. PERFORMANCE: one figure at a time, a few milliseconds a frame; each piece is thinned once and kept (KEEP).
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local FarBody = {}

local made = 0
local NAME, TAG, KEEPS = ClothesConfig.FarBodyName, ClothesConfig.FarBodyTag, ClothesConfig.FarBodyKeeps
local CELL_BODY, CELL_CLOTH, CELL_SMALL = 0.24, 0.21, 0.15
local CELL_LIMB = 0.13 -- (arms and legs: at 0.24 the knees and elbows were pinched to points)
-- A TOP AND ITS SLEEVES STAY WHOLE: thinned, their hems were cut into points and the sleeves had holes (a friend's phone,
-- 2027-01-01: "the avatars glitch"), and it saved next to nothing: they are 1,000 to 2,000 triangles a piece, the muscles under
-- them 45,000. A top with more triangles than WHOLE is thinned a little.
-- SHORTS AND A SINGLET TOO (a friend's computer, 2027-01-01: "u can see there is some type of tear ... sticking out"): thinned, the
-- seat and the legs of the shorts were torn open and the skin stood out of them.
local TOPS: { [string]: boolean } = { MuscleTop = true, LeftSleeve = true, RightSleeve = true, MuscleShorts = true, MuscleSinglet = true,
	MuscleJoggers = true, MuscleBenchShirt = true }
local WHOLE, CELL_TOP = 4200, 0.07
local CELL_GARMENT = 0.15
local TUCK_LOW = 0.045 -- (the hips and the thighs, whose cloth has room under it)
local COVER, TUCK = 0.32, 0.02 -- skin this near to cloth is drawn in this far (0.1 left the sleeves half empty; never left out: an
-- arm that moves would show the hole)
local GLOW_MOST = 1.3
-- A picture on the chest (CENTRAL on the spotters) stays itself: thinned it was a white smear.
local PRINT = "MusclePrint"
local KEEP = 260 -- thinned pieces kept
local STEP = 0.004 -- seconds of work before the frame goes on
local WAIT = 2.5 -- seconds after they are dressed (a body is often dressed again at once)
local TRIS_MOST = 10500 -- (armour is dense: its cells are made bigger until the whole twin fits)
local COARSER = { 1, 1.3, 1.65, 2.1 }
local BODY = { "LowerTorso", "UpperTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }

-- One piece thinned, in its own space at the size it is worn. `hold` = the names and shares of the bones of each point (garments).
type Thin = { at: { Vector3 }, way: { Vector3 }, colour: { Vector3 }, hold: { { any } }?, bones: { [string]: CFrame }, tris: { number },
	-- (a piece that stays whole keeps its own shading too: three directions for each triangle)
	turns: { [number]: { Vector3 } } }
local kept: { [string]: Thin } = {}
local order: { string } = {}

local began = os.clock()
local function breathe()
	if os.clock() - began > STEP then
		task.wait()
		began = os.clock()
	end
end

-- A picture as a small board of colours, read once.
local BOARD = 128
type Board = { px: buffer }
local boards: { [string]: Board | false } = {}
local function boardOf(uri: string?): Board?
	if uri == nil or uri == "" then
		return nil
	end
	local have = boards[uri]
	if have ~= nil then
		return if have then have else nil
	end
	local ok, board = pcall(function(): Board
		local image = AssetService:CreateEditableImageAsync(Content.fromUri(uri))
		local w, h = image.Size.X, image.Size.Y
		local all = image:ReadPixelsBuffer(Vector2.zero, image.Size)
		image:Destroy()
		local px = buffer.create(BOARD * BOARD * 3)
		for y = 0, BOARD - 1 do
			for x = 0, BOARD - 1 do
				local r, g, b = 0, 0, 0
				for t = 0, 3 do
					local sx = math.min(w - 1, (x + 0.25 + 0.5 * (t % 2)) * w // BOARD)
					local sy = math.min(h - 1, (y + 0.25 + 0.5 * (t // 2)) * h // BOARD)
					local i = (sy * w + sx) * 4
					r += buffer.readu8(all, i)
					g += buffer.readu8(all, i + 1)
					b += buffer.readu8(all, i + 2)
				end
				local o = (y * BOARD + x) * 3
				buffer.writeu8(px, o, r // 4)
				buffer.writeu8(px, o + 1, g // 4)
				buffer.writeu8(px, o + 2, b // 4)
			end
		end
		return { px = px }
	end)
	boards[uri] = if ok then board else false
	return if ok then board else nil
end
local function read(board: Board, uv: Vector2): Vector3
	local x = math.clamp(math.floor((uv.X % 1) * BOARD), 0, BOARD - 1)
	local y = math.clamp(math.floor((uv.Y % 1) * BOARD), 0, BOARD - 1)
	local o = (y * BOARD + x) * 3
	return Vector3.new(buffer.readu8(board.px, o), buffer.readu8(board.px, o + 1), buffer.readu8(board.px, o + 2)) / 255
end

local function rgb(c: Color3): Vector3
	return Vector3.new(c.R, c.G, c.B)
end

local function thin(part: MeshPart, wanted: number, top: boolean?): Thin?
	local ok, made = pcall(function()
		return AssetService:CreateEditableMeshAsync(part.MeshContent)
	end)
	if not ok or made == nil then
		return nil
	end
	local em = made :: EditableMesh
	local whole = top == true and #em:GetFaces() <= WHOLE
	local cell = if top then CELL_TOP else wanted
	local grow = if part.MeshSize.Magnitude > 0 then part.Size / part.MeshSize else Vector3.one
	-- its colours: the set's picture, a printed picture, or the colours of its points
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	local board: Board? = nil
	local glow: Board? = nil -- (the lava is nearly black without its glow)
	local glowTint = Vector3.one
	local tint = Vector3.one
	local own = rgb(part.Color)
	if look then
		pcall(function()
			board = boardOf(look.ColorMap)
			tint = rgb((look :: any).Color)
		end)
		pcall(function()
			glow = boardOf((look :: any).EmissiveMaskContent.Uri)
			glowTint = rgb(look.EmissiveTint) * math.min(look.EmissiveStrength, GLOW_MOST)
		end)
		if board then
			own = Vector3.one
		end
	elseif part.TextureID ~= "" then
		board = boardOf(part.TextureID)
	end
	local ids = em:GetVertices()
	local places = em:BatchGetValues(ids) :: { Vector3 }
	local cellOf: { [number]: number } = {}
	local cells: { [number]: number } = {}
	local out: Thin = { at = {}, way = {}, colour = {}, hold = nil, bones = {}, tris = {}, turns = {} }
	local count: { number } = {}
	local first: { number } = {}
	for i, id in ipairs(ids) do
		local p = places[i] * grow
		local key = if whole then i else (math.floor(p.X / cell + 0.5) + 512) * 1048576 + (math.floor(p.Y / cell + 0.5) + 512) * 1024 + math.floor(p.Z / cell + 0.5) + 512
		local c = cells[key]
		if c == nil then
			c = #out.at + 1
			cells[key] = c
			out.at[c], out.way[c], out.colour[c], count[c], first[c] = Vector3.zero, Vector3.zero, Vector3.zero, 0, id
		end
		out.at[c] += p
		count[c] += 1
		cellOf[id] = c
		places[i] = p
	end
	local placeOf: { [number]: Vector3 } = {}
	for i, id in ipairs(ids) do
		placeOf[id] = places[i]
	end
	for c = 1, #out.at do
		out.at[c] /= count[c]
	end
	breathe()
	local shades: { [number]: Vector3 } = {}
	if board == nil then
		local colourIds = em:GetColors()
		if #colourIds > 0 then
			for i, c in ipairs(em:BatchGetValues(colourIds) :: { Color3 }) do
				shades[colourIds[i]] = rgb(c)
			end
		end
	end
	local weight = table.create(#out.at, 0)
	-- (which way a point faces: from the triangles that are left. A hem's turned-in edge, gone in the thinning, left blotches)
	local faces = table.create(#out.at, Vector3.zero)
	local seen: { [number]: boolean } = {}
	local most = #out.at + 1
	for n, face in ipairs(em:GetFaces()) do
		if n % 400 == 0 then
			breathe()
		end
		local v = em:GetFaceVertices(face)
		local pa, pb, pc = placeOf[v[1]], placeOf[v[2]], placeOf[v[3]]
		local across = (pb - pa):Cross(pc - pa)
		local area = across.Magnitude
		local a, b, c = cellOf[v[1]], cellOf[v[2]], cellOf[v[3]]
		local paints: { Vector3 }? = nil
		if board then
			local uv = em:GetFaceUVs(face)
			if uv[1] and uv[2] and uv[3] then
				local picture: Board = board
				local function at(id: number): Vector3
					local place = em:GetUV(id) :: Vector2
					local c = read(picture, place)
					return if glow then c + read(glow, place) * glowTint else c
				end
				paints = { at(uv[1]), at(uv[2]), at(uv[3]) }
			end
		else
			local col = em:GetFaceColors(face)
			if col[1] then
				local one = shades[col[1]] or Vector3.one
				paints = { one, shades[col[2]] or one, shades[col[3]] or one }
			end
		end
		for k, at in ipairs({ a, b, c }) do
			out.way[at] += across
			out.colour[at] += (if paints then paints[k] else Vector3.one) * area
			weight[at] += area
		end
		if a ~= b and b ~= c and a ~= c then
			for _, at in ipairs({ a, b, c }) do
				faces[at] += across
			end
			-- (the same three points once each way round)
			local x, y, z = a, b, c
			while x > y or x > z do
				x, y, z = y, z, x
			end
			local key = (x * most + y) * most + z
			if not seen[key] then
				seen[key] = true
				if whole then
					local turn = {}
					for k, id in ipairs(em:GetFaceNormals(face)) do
						turn[k] = em:GetNormal(id) or Vector3.yAxis
					end
					if #turn == 3 then
						out.turns[#out.tris + 1] = turn
					end
				end
				table.insert(out.tris, a)
				table.insert(out.tris, b)
				table.insert(out.tris, c)
			end
		end
	end
	breathe()
	for c = 1, #out.at do
		if faces[c].Magnitude > 1e-5 then
			out.way[c] = faces[c]
		end
		out.way[c] = if out.way[c].Magnitude > 1e-9 then out.way[c].Unit else Vector3.yAxis
		out.colour[c] = if weight[c] > 0 then out.colour[c] / weight[c] * own * tint else own
	end
	breathe()
	local bones = em:GetBones()
	if #bones > 0 then
		local names: { [number]: string } = {}
		for _, bone in ipairs(bones) do
			local name = em:GetBoneName(bone)
			names[bone] = name
			local cf = em:GetBoneCFrame(bone)
			out.bones[name] = CFrame.new(cf.Position * grow) * cf.Rotation
		end
		local hold = table.create(#out.at) :: { { any } }
		for c, id in ipairs(first) do
			local who, share = em:GetVertexBones(id), em:GetVertexBoneWeights(id)
			local row = {}
			for k, bone in ipairs(who) do
				table.insert(row, names[bone])
				table.insert(row, share[k])
			end
			hold[c] = row
		end
		out.hold = hold
	end
	em:Destroy()
	breathe()
	return out
end

local function thinned(part: MeshPart, key: string?, cell: number, top: boolean?): Thin?
	local full = if key then string.format("%s|%s|%s|%.2f", key, part.Color:ToHex(), tostring(part.Size), cell) else nil
	if full and kept[full] then
		return kept[full]
	end
	local made = thin(part, cell, top)
	if full and made then
		kept[full] = made
		table.insert(order, full)
		if #order > KEEP then
			kept[table.remove(order, 1) :: string] = nil
		end
	end
	return made
end

-- The body piece a worn piece is fastened to, directly or through another worn piece, and where it sits on it.
local function fastened(part: BasePart, body: { [string]: BasePart }): (string?, CFrame)
	local at: BasePart = part
	for _ = 1, 4 do
		local nextOne: BasePart? = nil
		-- (its own fastenings first: a coach's original waits outside the world, where GetJoints finds nothing)
		local joints = at:GetChildren()
		for _, joint in ipairs(at:GetJoints()) do
			table.insert(joints, joint)
		end
		for _, joint in ipairs(joints) do
			local one = joint :: any
			local other = if joint:IsA("WeldConstraint") or joint:IsA("JointInstance") then (if one.Part0 == at then one.Part1 else one.Part0) else nil
			if other then
				if body[other.Name] == other or other.Name == "Head" then
					return other.Name, other.CFrame:ToObjectSpace(part.CFrame)
				end
				nextOne = nextOne or other
			end
		end
		if nextOne == nil then
			return nil, CFrame.identity
		end
		at = nextOne
	end
	return nil, CFrame.identity
end

local function make(figure: Model, rest: { [string]: CFrame }, bodyKey: string, outfit: Instance)
	local body: { [string]: BasePart } = {}
	for _, name in ipairs(BODY) do
		local piece = figure:FindFirstChild(name)
		if not (piece and piece:IsA("MeshPart") and rest[name]) then
			return
		end
		body[name] = piece
	end
	-- (where the head sits at rest: from its neck; hair and what is worn on the head hang on it)
	local head = figure:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local neck = figure:FindFirstChild("Neck", true) :: any
		local on: CFrame? = nil
		if neck and neck:IsA("AnimationConstraint") and neck.Attachment0 and neck.Attachment1 then
			on = neck.Attachment0.CFrame * neck.Attachment1.CFrame:Inverse()
		elseif neck and neck:IsA("Motor6D") then
			on = neck.C0 * neck.C1:Inverse()
		end
		if on then
			rest = table.clone(rest)
			rest.Head = rest.UpperTorso * on
			body.Head = head
		end
	end
	local function gone(): boolean
		return figure.Parent == nil or outfit.Parent ~= figure or outfit.Name ~= ClothesConfig.FolderName
	end
	type Laid = { thin: Thin, at: CFrame, home: string, skin: boolean }
	local laid: { Laid } = {}
	local keeps: { string } = {}
	for _, coarse in ipairs(COARSER) do
		laid, keeps = {}, { "Head" }
		for _, name in ipairs(BODY) do
			local piece = body[name] :: MeshPart
			local t = thinned(piece, bodyKey .. "|" .. name, (if name:find("Hand") or name:find("Foot") then CELL_SMALL
				elseif name:find("Arm") or name:find("Leg") then CELL_LIMB else CELL_BODY) * coarse)
			if t == nil or gone() then
				return
			end
			table.insert(laid, { thin = t, at = rest[name], home = name, skin = true })
		end
		for _, holder in ipairs({ outfit } :: { Instance }) do
			for _, piece in ipairs(holder:GetDescendants()) do
				if not piece:IsA("BasePart") or piece.Transparency >= 0.95 then
					continue
				elseif piece.Name == PRINT then
					table.insert(keeps, piece.Name)
					continue
				end
				local home, at = fastened(piece, body)
				local t: Thin? = nil
				-- (what is on the head is seen against the face, which stays: it goes with it when it is small)
				if home and rest[home] and piece:IsA("MeshPart") then
					local number = piece:GetAttribute("MuscleWearMade")
					local key = if typeof(number) == "number" then "made" .. number elseif piece.MeshId ~= "" then piece.MeshId else nil
					local fitted = number ~= nil and piece:FindFirstChildOfClass("SurfaceAppearance") == nil
					t = thinned(piece, key, (if piece.Size.Magnitude < 1.6 then CELL_SMALL elseif fitted then CELL_GARMENT else CELL_CLOTH) * coarse,
						fitted and TOPS[piece.Name])
				end
				if gone() then
					return
				end
				if t and home then
					table.insert(laid, { thin = t, at = rest[home] * at, home = home, skin = false })
				else
					table.insert(keeps, piece.Name)
				end
			end
		end
		local all = 0
		for _, one in ipairs(laid) do
			all += #one.thin.tris // 3
		end
		if all <= TRIS_MOST then
			break
		end
	end
	-- where there is cloth
	local cloth: { [number]: { Vector3 } } = {}
	local function cellAt(p: Vector3, dx: number, dy: number, dz: number): number
		return (math.floor(p.X / COVER) + dx + 512) * 1048576 + (math.floor(p.Y / COVER) + dy + 512) * 1024 + math.floor(p.Z / COVER) + dz + 512
	end
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, one in ipairs(laid) do
		for i, p in ipairs(one.thin.at) do
			local w = one.at * p
			low, high = low:Min(w), high:Max(w)
			if not one.skin then
				local key = cellAt(w, 0, 0, 0)
				local list = cloth[key]
				if list then
					table.insert(list, w)
				else
					cloth[key] = { w }
				end
			end
		end
	end
	breathe()
	local middle = (low + high) / 2
	local em = AssetService:CreateEditableMesh()
	local boneIds: { [string]: number } = {}
	local function bone(name: string, at: CFrame): number
		local id = boneIds[name]
		if id == nil then
			id = em:AddBone({ Name = name, CFrame = CFrame.new(-middle) * at, Virtual = false })
			boneIds[name] = id
		end
		return id
	end
	local plainUV = em:AddUV(Vector2.new(0.5, 0.5))
	for _, one in ipairs(laid) do
		local t = one.thin
		local own = bone("Far_" .. one.home, rest[one.home])
		local ids, ways, colours = table.create(#t.at, 0), table.create(#t.at, 0), table.create(#t.at, 0)
		for i, p in ipairs(t.at) do
			if i % 200 == 0 then
				breathe()
			end
			local w, n = one.at * p, one.at:VectorToWorldSpace(t.way[i])
			if one.skin then
				local covered = false
				for dx = -1, 1 do
					for dy = -1, 1 do
						for dz = -1, 1 do
							for _, q in ipairs(if covered then {} else cloth[cellAt(w, dx, dy, dz)] or {}) do
								if (q - w).Magnitude < COVER then
									covered = true
									break
								end
							end
						end
					end
				end
				if covered then
					w -= n * (if one.home == "LowerTorso" or one.home:find("UpperLeg") then TUCK_LOW else TUCK)
				end
			end
			local id = em:AddVertex(w - middle)
			ids[i] = id
			ways[i] = em:AddNormal(n)
			local c = t.colour[i]
			colours[i] = em:AddColor(Color3.new(math.clamp(c.X, 0, 1), math.clamp(c.Y, 0, 1), math.clamp(c.Z, 0, 1)), 1)
			local row = if t.hold then t.hold[i] else nil
			if row and #row > 0 then
				local who, share = {}, {}
				for k = 1, #row, 2 do
					table.insert(who, bone(row[k], one.at * t.bones[row[k]]))
					table.insert(share, row[k + 1])
				end
				em:SetVertexBones(id, who)
				em:SetVertexBoneWeights(id, share)
			else
				em:SetVertexBones(id, { own })
				em:SetVertexBoneWeights(id, { 1 })
			end
		end
		for i = 1, #t.tris, 3 do
			local a, b, c = t.tris[i], t.tris[i + 1], t.tris[i + 2]
			local face = em:AddTriangle(ids[a], ids[b], ids[c])
			local turn = t.turns[i]
			em:SetFaceNormals(face, if turn then { em:AddNormal(one.at:VectorToWorldSpace(turn[1])), em:AddNormal(one.at:VectorToWorldSpace(turn[2])),
				em:AddNormal(one.at:VectorToWorldSpace(turn[3])) } else { ways[a], ways[b], ways[c] })
			em:SetFaceColors(face, { colours[a], colours[b], colours[c] })
			em:SetFaceUVs(face, { plainUV, plainUV, plainUV })
			if i % 600 == 1 then
				breathe()
			end
		end
	end
	if gone() then
		em:Destroy()
		return
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	em:Destroy()
	if result ~= Enum.CreateContentResult.Success then
		warn("[FarBody] " .. figure.Name .. ": " .. tostring(result))
		return
	end
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box }) :: MeshPart
	if gone() then
		part:Destroy()
		return
	end
	part.Name = NAME
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless, part.CastShadow = false, false, false, false, true, false
	part.Material, part.Color, part.Transparency = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), 1
	part:SetAttribute(KEEPS, table.concat(keeps, ","))
	made += 1
	part:SetAttribute(ClothesConfig.FarBodyNumber, made)
	for name, piece in pairs(body) do
		if boneIds["Far_" .. name] and piece:FindFirstChild("Far_" .. name) == nil then
			local joint = Instance.new("Bone")
			joint.Name = "Far_" .. name
			joint.Parent = piece
		end
	end
	local onto = body.LowerTorso
	part.CFrame = onto.CFrame * rest.LowerTorso:Inverse() * CFrame.new(middle)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = onto, part, part
	FarBody.clear(figure)
	CollectionService:AddTag(part, TAG)
	part.Parent = figure
end

-- Takes a figure's twin away (its clothes change).
function FarBody.clear(figure: Model)
	for _, child in ipairs(figure:GetChildren()) do
		if child.Name == NAME then
			child:Destroy()
		end
	end
end

type Ask = { figure: Model, rest: { [string]: CFrame }, key: string, outfit: Instance, at: number }
local asks: { Ask } = {}
local working = false
-- `figure` has just been dressed in `outfit`; `rest` = where its body's pieces are at rest, `bodyKey` = which body it is.
function FarBody.dressed(figure: Model, rest: { [string]: CFrame }, bodyKey: string, outfit: Instance)
	for i = #asks, 1, -1 do
		if asks[i].figure == figure then
			table.remove(asks, i)
		end
	end
	table.insert(asks, { figure = figure, rest = rest, key = bodyKey, outfit = outfit, at = os.clock() + WAIT })
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #asks > 0 do
			local ask = asks[1]
			if ask.at > os.clock() then
				task.wait(0.2)
				continue
			end
			table.remove(asks, 1)
			began = os.clock()
			if ask.figure.Parent ~= nil and ask.outfit.Parent == ask.figure then
				local ok, err = pcall(make, ask.figure, ask.rest, ask.key, ask.outfit)
				if not ok then
					warn("[FarBody] " .. ask.figure.Name .. ": " .. tostring(err))
				end
			end
			task.wait()
		end
		working = false
	end)
end

return FarBody
