--!strict
--[[
	MuscleSkin
	Server / Economy

	A fitted piece of gear MADE OF its skin's material (GearSkinConfig, the Lava set): MuscleCrust builds the shape, this
	gives every triangle its place in the skin's picture and puts the glowing SurfaceAppearance on the part. The tag lets
	every screen make it breathe and throw embers (client World/GearGlow). Appearance only.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))
local MuscleCrust = require(script.Parent:WaitForChild("MuscleCrust"))
local MuscleLaps = require(script.Parent:WaitForChild("MuscleLaps"))
local MuscleArmour = require(script.Parent:WaitForChild("MuscleArmour"))
local MuscleGown = require(script.Parent:WaitForChild("MuscleGown"))

local MuscleSkin = {}

export type Frame = { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }

-- The skin with this name, or nil (no such skin, or its pictures aren't uploaded: the piece wears its plain colours).
function MuscleSkin.of(name: string?): GearSkinConfig.Skin?
	return GearSkinConfig.find(name)
end

-- A copy of the skin's look: a SurfaceAppearance in ServerStorage.GearLooks (default.project.json holds its picture ids:
-- a script may not set a glow mask from an uploaded picture, only copy an appearance that has one; Studio 2026-12-23).
local function appearance(skin: GearSkinConfig.Skin, name: string?): SurfaceAppearance?
	local which = name or skin.look -- (a dress has a second picture)
	local folder = ServerStorage:FindFirstChild(GearSkinConfig.LooksFolder)
	local template = folder and folder:FindFirstChild(which)
	if not (template and template:IsA("SurfaceAppearance")) then
		warn("[MuscleSkin] no look " .. which .. " in ServerStorage." .. GearSkinConfig.LooksFolder)
		return nil
	end
	local look = template:Clone()
	look.Name = GearSkinConfig.AppearanceName
	look:SetAttribute("Look", which) -- (a player's script may not read which pictures it has: client MuscleWearGate)
	look.EmissiveTint = skin.tint
	look.EmissiveStrength = skin.strength
	return look
end

-- A part of a dress (MuscleGown) with its picture: every triangle already knows its three places in it.
function MuscleSkin.dress(made: MuscleGown.Made, skin: GearSkinConfig.Skin, picture: string, plain: Color3, joints: { string }?,
	bindAt: { [string]: Vector3 }?): (MeshPart?, Vector3)
	local look = appearance(skin, picture)
	local at = 0
	local part, centre = MuscleGear.build(made.piece, { Lava = if look then Color3.new(1, 1, 1) else plain }, joints, bindAt, function(em)
		local places: { [number]: number } = {}
		local function place(u: number, v: number): number
			local key = math.round(u * 8192) * 65536 + math.round(v * 8192)
			local id = places[key]
			if id == nil then
				id = em:AddUV(Vector2.new(u, v))
				places[key] = id
			end
			return id
		end
		return function(face: number)
			at += 1
			local r = made.reads[at]
			em:SetFaceUVs(face, { place(r[2], r[3]), place(r[4], r[5]), place(r[6], r[7]) })
		end
	end)
	if part then
		part.DoubleSided = skin.twoSided == true
		if look then
			look.Parent = part
			part.Color = plain
			part:SetAttribute(GearSkinConfig.SkinAttribute, skin.look)
			CollectionService:AddTag(part, GearSkinConfig.Tag)
		end
	end
	return part, centre
end

-- The piece in its skin. `kind` = how it is built (GearSkinConfig pieces); `under` = the heights another piece covers. Same results
-- as MuscleGear.build.
function MuscleSkin.build(piece: MuscleGear.Piece, skin: GearSkinConfig.Skin, kind: string, palette: { [string]: Color3 },
	frame: Frame, joints: { string }?, bindAt: { [string]: Vector3 }?, under: { number }?): (MeshPart?, Vector3)
	local own = skin.belt
	if own and kind == "Belt" then
		local part, centre = MuscleSkin.dress(MuscleGown.belt(piece, frame, own), skin, own.look, skin.plain.Belt, joints, bindAt)
		if part then
			part.DoubleSided = false -- (a closed strap, also in a dress whose skirt is drawn from both sides)
		end
		return part, centre
	end
	local gown = skin.gown
	if gown then
		if kind == "Singlet" then
			local made = MuscleGown.cover(piece, frame, { 0.003, 0.003, 0.997, 0.955 }, { Piping = gown.edge }, under, gown.sweet)
			if gown.fur and gown.fur.Singlet then
				made = MuscleGown.furred(made, piece, frame, kind, under, gown.fur.Singlet)
			end
			return MuscleSkin.dress(made, skin, skin.look, skin.plain.Singlet, joints, bindAt)
		elseif gown.rects[kind] then
			local made = MuscleGown.cover(piece, frame, gown.rects[kind], {})
			if gown.fur and gown.fur[kind] then
				made = MuscleGown.furred(made, piece, frame, kind, nil, gown.fur[kind])
			end
			return MuscleSkin.dress(made, skin, gown.look, skin.plain[kind], joints, bindAt)
		end
		return MuscleGear.build(piece, palette, joints, bindAt)
	end
	local look = appearance(skin)
	local how = skin.pieces[kind]
	local laps = if skin.laps then skin.laps[kind] else nil
	local armour = if skin.armour then skin.armour[kind] else nil
	local turns = if laps then laps.turns elseif how then how.turns else 1
	if look == nil or (how == nil and laps == nil and armour == nil) then
		return MuscleGear.build(piece, palette, joints, bindAt)
	end
	local lava, reads
	if armour then
		lava, reads = MuscleArmour.build(piece, armour, frame, under, joints)
	elseif laps then
		lava, reads = MuscleLaps.build(piece, laps, frame, under)
	else
		lava, reads = MuscleCrust.build(piece, how, frame, 4711 + #piece.points, under)
	end
	local rockTall = (skin.rock[2] - skin.rock[1]) -- (of the picture's height, as many studs a pixel as across)
	local meltTall = skin.melt[2] - skin.melt[1]
	local function placeOf(what: string, x: number, y: number): Vector2
		if what == "Melt" then
			return Vector2.new(x * turns, skin.melt[1] + math.clamp(y / skin.meltStuds, 0, 1) * meltTall)
		elseif what == "Rock" then
			return Vector2.new(x / skin.rockStuds, skin.rock[1] + 0.004 + math.clamp(y / skin.rockStuds, 0, rockTall - 0.008))
		elseif what == "Heat" then
			return Vector2.new(math.clamp(x, 0.01, 0.99), skin.heat)
		end
		local row = if skin.bands and string.sub(what, 1, 5) == "Band:" then skin.bands[string.sub(what, 6)] else nil
		if row then
			return Vector2.new(x * turns, row[1] + math.clamp(y, 0, 1) * (row[2] - row[1]))
		end
		local spot = skin.spots[string.sub(what, 6)] or skin.spots.Lever
		return Vector2.new(spot[1], spot[2])
	end
	local at = 0
	local part, centre = MuscleGear.build(lava, { Lava = Color3.new(1, 1, 1) }, joints, bindAt, function(em)
		-- (corners at the same place in the picture share it: with one of its own for every corner no two triangles shared a
		--  point any more, three times the data to send, and a sleeve came to a player's screen half a minute late,
		--  Studio 2026-12-23)
		local places: { [number]: number } = {}
		local function place(what: string, x: number, y: number): number
			local uv = placeOf(what, x, y)
			local key = math.round(uv.X * 8192) * 65536 + math.round(uv.Y * 8192)
			local id = places[key]
			if id == nil then
				id = em:AddUV(uv)
				places[key] = id
			end
			return id
		end
		return function(face: number)
			at += 1 -- (build goes through the triangles in order)
			local read = reads[at]
			em:SetFaceUVs(face, { place(read[1], read[2], read[3]), place(read[1], read[4], read[5]),
				place(read[1], read[6], read[7]) })
		end
	end)
	if part then
		look.Parent = part
		part.DoubleSided = skin.twoSided == true
		part.Color = skin.plain[kind] or part.Color
		part:SetAttribute(GearSkinConfig.SkinAttribute, skin.look)
		CollectionService:AddTag(part, GearSkinConfig.Tag)
	end
	return part, centre
end

--[[
	A plain cloth piece (a coat, MuscleCoat) in a skin's own materials: `rows` says which band of the picture each of its
	colours is made of, and which part of that band (0 to 1), so a flat cloth keeps clear of a band's drawn folds. The
	picture goes round the figure: `repeats` times once round, `tall` studs for the band's part, back and forth.
]]
export type ClothRow = { band: string, from: number, to: number, tall: number }
function MuscleSkin.cloth(piece: MuscleGear.Piece, skin: GearSkinConfig.Skin, rows: { [string]: ClothRow }, palette: { [string]: Color3 },
	repeats: number, joints: { string }?, bindAt: { [string]: Vector3 }?): (MeshPart?, Vector3)
	local look = appearance(skin)
	local bands = skin.bands
	if look == nil or bands == nil then
		return MuscleGear.build(piece, palette, joints, bindAt)
	end
	local white: { [string]: Color3 } = {}
	for _, name in ipairs(piece.colours) do
		white[name] = Color3.new(1, 1, 1)
	end
	local part, centre = MuscleGear.build(piece, white, joints, bindAt, function(em)
		local places: { [number]: number } = {}
		local function place(u: number, v: number): number
			local key = math.round(u * 8192) * 65536 + math.round(v * 8192)
			local id = places[key]
			if id == nil then
				id = em:AddUV(Vector2.new(u, v))
				places[key] = id
			end
			return id
		end
		local P = piece.points
		return function(face: number, a: number, b: number, c: number, colour: number)
			local row = rows[piece.colours[colour + 1]]
			local band = bands[row.band]
			local first: number? = nil
			local at = table.create(3, 0)
			for k, id in ipairs({ a, b, c }) do
				local x, y, z = P[id * 3 + 1], P[id * 3 + 2], P[id * 3 + 3]
				local turn = math.atan2(x, z) / (2 * math.pi)
				if first == nil then
					first = turn
				elseif turn - (first :: number) > 0.5 then -- (a triangle across the back's middle line)
					turn -= 1
				elseif turn - (first :: number) < -0.5 then
					turn += 1
				end
				local fold = (y / row.tall) % 2
				local down = row.from + (row.to - row.from) * (if fold > 1 then 2 - fold else fold)
				at[k] = place((turn + 1) * repeats, band[1] + down * (band[2] - band[1]))
			end
			em:SetFaceUVs(face, at)
		end
	end)
	if part then
		look.Parent = part
		part.Color = skin.plain.Cloth
		part:SetAttribute(GearSkinConfig.SkinAttribute, skin.look)
	end
	return part, centre
end

return MuscleSkin
