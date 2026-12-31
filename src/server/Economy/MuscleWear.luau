--!strict
--[[
	MuscleWear: puts the muscle body's clothes on a character (GAME_DESIGN §38.8: shorts are always on; a singlet
	replaces them; the lever belt goes over either). Since 2026-12-22 also the CLOTHES page's plain clothes: a T-shirt,
	long sleeve or tank top (optional), joggers in place of the shorts, and sneakers.

	A muscle body has no fixed builds, so nothing here is an uploaded model. For each body the game FITS the garment
	(MuscleGearFit, a copy of the Blender tools) and BUILDS it as one bendable piece (MuscleGear). Both are slow enough
	to matter (a fit is a few hundred milliseconds of server time), so this module keeps:
	  * the FITS, one per body and cut: a body is its weight class and rounded lift levels, the same key MuscleBody
	    keeps its pieces under, so every lifter with that body shares the fit;
	  * the BUILT pieces, one per fit and set of colours, copied onto each wearer.
	Both are forgotten oldest-first past a fixed number, so memory stays bounded however many bodies pass through.

	It decides nothing about who wears what: the caller says the cut and the colours (LifterBodyService.dressOutfit).
	The clothes go in the character's ClothesConfig.FolderName folder at the moment the new ones are ready. The hips'
	body piece takes the garment's main colour: all of it lies under the shorts or singlet, and it is what shows if a
	bent hip ever opens the cloth.

	NEVER HALF DRESSED ON ANYONE'S SCREEN (user 2026-12-22, on a test picture of a bare body with red scraps at the
	hips, its painted hips' piece: "make sure that does NOT ever happen"). A player's game can draw a new outfit only a
	moment after it arrives (0.1 to 0.55 s in Studio, the first time a garment is made), so the outfit being replaced
	is NOT removed here: it stays on the body for OLD_KEEP seconds under ClothesConfig.OldFolderName, and each
	player's own game swaps the two in one frame once the new one can be drawn (client World/MuscleWearGate). A body
	with no clothes at all (just spawned, just grown in place) carries ClothesConfig.BareAttribute while its first
	ones are made, and the same client code keeps it out of sight until they are on.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Players = game:GetService("Players")
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local CoachBodyConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachBodyConfig"))

local FarBody = require(script.Parent:WaitForChild("FarBody"))
local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))
local MuscleCoat = require(script.Parent:WaitForChild("MuscleCoat"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))
local MuscleGearFit = require(script.Parent:WaitForChild("MuscleGearFit"))
local MuscleGearLimbs = require(script.Parent:WaitForChild("MuscleGearLimbs"))
local MuscleGown = require(script.Parent:WaitForChild("MuscleGown"))
local MuscleSkin = require(script.Parent:WaitForChild("MuscleSkin"))
local WornProps = require(script.Parent:WaitForChild("WornProps"))

local MuscleWear = {}

export type Want = {
	cut: string, -- "shorts", "joggers" (long legs down to the ankle) or "singlet"
	main: Color3,
	panel: Color3, -- the singlet's side panels (unused on shorts)
	piping: Color3, -- the singlet's edges; the shorts' waistband and hems
	belt: { [string]: Color3 }?, -- a lever belt in these colours (Outer, Lining, Stitch, Lever), or none
	-- knee sleeves ("sleeve": Body, Stripes, Patch) or knee wraps ("wrap": Body, Stripes, Accent) on both knees, or none
	knees: { kind: string, colours: { [string]: Color3 } }?,
	wrists: { [string]: Color3 }?, -- wrist wraps on both wrists (Body, Stripes, Tail), or none
	-- a bench shirt under the singlet, in its shop Body colour (one solid colour), or none
	benchShirt: { [string]: Color3 }?,
	-- a picture printed on the singlet (ShopConfig `print`, the TTT singlet, GAME_DESIGN §47), or none: mode "wrap" =
	-- all over the cloth (MuscleGear.wrapUV), else a chest print (MuscleGear.buildPrint)
	print: any?,
	-- a plain shirt: style "Tee", "LongSleeve" or "Tank" (ClothesConfig ids), its cloth and its collar / hems; or none.
	-- Worn loose by itself, pulled in under a belt, close under a singlet (a tank is not drawn under a singlet).
	-- `print`: a picture on its chest and its back (MuscleGear.buildPrint), the spotters' CENTRAL.
	top: { style: string, main: Color3, trim: Color3, print: any? }?,
	-- sneakers: the upper, the sole, the toe cap / heel tab / collar, the lace strip; or none (bare feet)
	shoes: { [string]: Color3 }?,
	-- skins (GearSkinConfig, by band: Singlet, Belt, Knees, Wrists): a glowing picture round that piece, or none
	skins: { [string]: string }?,
	-- a long open coat over everything (MuscleCoat): its cloth, lining and rope, in a skin's materials when `skin` is set
	coat: { main: Color3, lining: Color3, rope: Color3, skin: string?, cut: string? }?,
	-- solid things worn or carried, by name (WornPropConfig: a mask, a token, a lantern, an oar), laid on the clothes
	props: { string }?,
}

-- (raised from 60 / 40 on 2026-12-22: a body's plain clothes add up to seven fits, a shirt's body and sleeves, the
--  joggers and two shoes, to the gear's)
local MAX_FITS = 120 -- fitted garments kept (each a few thousand numbers)
local MAX_BUILT = 80 -- built pieces kept, ready to copy
local BELT_CLEAR_BARE, BELT_CLEAR_CLOTH = 0.02, 0.045 -- the belt's inner face off the body (MuscleGearFit.belt)
-- PLAIN CLOTHES ARE MATTE (shirts, their sleeves, joggers): every piece is built in shiny SmoothPlastic, right for a
-- singlet or a belt, but a T-shirt's round shoulder with a highlight on it read as a shoulder pad (user 2026-12-22,
-- looking at the game: "shoulder look a little too round like its armor"). Plastic is the engine's soft one: the
-- SAME colour as SmoothPlastic (a shirt still matches its swatch in the CLOTHES menu), a faint grain, no sharp
-- highlight. Looked at side by side on one body in a Studio play test, 2026-12-22: Rubber, Sand and Cardboard darken
-- the colour by about a fifth and speckle it, Fabric is a coarse knit like a jumper, Plaster blotchy, Carpet
-- speckled; the game's own Suit_RoughCanvas weave reads clearly as cloth but is a little darker and a bolder look.
local COTTON = Enum.Material.Plastic
local SERIAL = "MuscleWearSerial" -- on the character: the latest request wins
local OLD_KEEP = 20 -- (3 until 2026-12-24, MuscleWearGate READY_MAX_OVER_OLD + PICTURES_MAX; 8 until 2026-12-28: on a slow connection a themed set's pictures took longer, and the lifter was gone from sight) seconds the replaced outfit stays on the body (out of sight on a screen once the new one is drawn)
-- (a piece lost on the way is made again and the outfit put on again, MuscleWear.again: the one still on show meanwhile was
--  gone after 8 seconds and the lifter with it for two, Studio 2026-12-26. So each new outfit gives those before it their time again)
local OLD_KEEP_MOST = 36
local TINT_AFTER = 0.6 -- seconds after the swap before legs or arms take their new cloth's colour (see dress)
local CLEAR_NOTICE = 0.15 -- seconds between the news that a body's clothes are coming off and their going
local BARE_MAX = 12 -- seconds a body cleared of its clothes (regrow) is marked bare at most, should no dress follow
local SKIN = "MuscleWearSkin" -- on the hips' piece: its own skin colour, kept in case it is ever needed back
-- (and on each leg and arm piece: under joggers the legs' pieces take the joggers' colour, under a long sleeve the arms'
--  pieces the shirt's, and get their skin back when the clothes change. As with the hips: the whole piece lies inside
--  the cloth, and it is what shows if a deep bend ever opens the cloth at the knee or the elbow: cloth, never skin)
local LEGS = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local ARMS = { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
local BELT_FALLBACK: { [string]: Color3 } = {
	Outer = Color3.fromRGB(22, 22, 24), Lining = Color3.fromRGB(190, 28, 36), Stitch = Color3.fromRGB(78, 78, 82),
	Lever = Color3.fromRGB(150, 152, 158),
}
local BELT_HOLES = Color3.fromRGB(8, 8, 9)
local BELT_BADGE = Color3.fromRGB(16, 16, 18)

-- A small keep-the-newest store: get(key) and put(key, value); the oldest entry is dropped (and `drop`ped) when full.
local function newStore<T>(limit: number, drop: ((T) -> ())?)
	local values: { [string]: T } = {}
	local order: { string } = {}
	local store = {}
	function store.get(key: string): T?
		return values[key]
	end
	function store.put(key: string, value: T)
		if values[key] == nil then
			table.insert(order, key)
			if #order > limit then
				local oldest = table.remove(order, 1) :: string
				local gone = values[oldest]
				values[oldest] = nil
				if gone ~= nil and drop then
					drop(gone)
				end
			end
		end
		values[key] = value
	end
	function store.forget(key: string)
		local at = table.find(order, key)
		if at then
			table.remove(order, at)
		end
		local gone = values[key]
		values[key] = nil
		if gone ~= nil and drop then
			drop(gone)
		end
	end
	return store
end

type Built = { part: MeshPart, centre: Vector3 }
local fits = newStore(MAX_FITS, nil :: ((any) -> ())?)
local built = newStore(MAX_BUILT, function(entry: Built)
	entry.part:Destroy()
end)
-- (which built piece a worn one was copied from: a number on the piece, MADE, and its key here. See MuscleWear.again)
local MADE = "MuscleWearMade"
local madeKeys: { [number]: string } = {}
local madeCount = 0
local fitting: { [string]: boolean } = {} -- a fit under way: others wanting the same one wait for it

local function hex(c: Color3): string
	return c:ToHex()
end

-- Where the body's joints sit in its rest frame, as the fitter wants them.
local function jointPlaces(t: MuscleBody.Templates): { [string]: Vector3 }?
	local child = { Waist = "UpperTorso", LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftShoulder = "LeftUpperArm" }
	local upper = t.rest.UpperTorso
	if upper == nil then
		return nil
	end
	local at: { [string]: Vector3 } = { Neck = upper.Position + t.neckMark }
	for joint, part in pairs(child) do
		local rest, info = t.rest[part], (t.joints :: any)[joint]
		if rest == nil or info == nil then
			return nil
		end
		at[joint] = rest.Position + info.inChild
	end
	return at
end

-- One fit per key, made once however many ask at the same moment. `make` may yield.
local function fitOnce(key: string, make: () -> any): any
	while fitting[key] do
		task.wait(0.05)
	end
	local have = fits.get(key)
	if have ~= nil then
		return have
	end
	fitting[key] = true
	local ok, result = pcall(make)
	fitting[key] = nil
	if not ok then
		warn("[MuscleWear] fit " .. key .. " failed: " .. tostring(result))
		return nil
	end
	if result ~= nil then
		fits.put(key, result)
	end
	return result
end

-- A copy of the built piece for `key` (the fit and its colours), building it the first time.
local function copyOf(key: string, make: () -> (MeshPart?, Vector3)): (MeshPart?, Vector3)
	local have = built.get(key)
	if have == nil then
		local part, centre = make()
		if part == nil then
			return nil, centre
		end
		have = { part = part, centre = centre }
		madeCount += 1
		madeKeys[madeCount] = key
		madeKeys[madeCount - MAX_BUILT * 4] = nil
		part:SetAttribute(MADE, madeCount)
		built.put(key, have)
	end
	local entry = have :: Built
	return entry.part:Clone(), entry.centre
end

--[[
	Dresses `character` (a muscle body: it carries ClothesConfig.MuscleStatsAttribute and MuscleClassAttribute) as
	`want` says. Yields while a garment is fitted for the first time; call it in its own thread. Returns whether the
	clothes went on. A later call for the same character overtakes an earlier one still fitting.
]]
--[[
	Takes `character`'s muscle-body clothes off and cancels any dressing still under way (its result is thrown away).
	For a body about to be swapped where it stands (LifterBodyService.regrow): the clothes are welded to the old body
	pieces and fell off with them, and a dress still fitting could land on the old pieces; once, after a regrow
	overlapped a dress, the lifter wore its limb gear with no singlet and no shorts (Studio 2026-12-15).
]]
-- (the body has no clothes on and they are being made: every player's game keeps it out of sight, MuscleWearGate)
local function markBare(character: Model)
	CollectionService:AddTag(character, ClothesConfig.FigureTag)
	character:SetAttribute(ClothesConfig.BareAttribute, true)
end

MuscleWear.markBare = markBare

-- (what each character was last asked to wear: MuscleWear.warm makes the same for the body it is about to get)
local lastWant: { [Model]: Want } = {}

function MuscleWear.clear(character: Model)
	local serial = ((character:GetAttribute(SERIAL) :: number?) or 0) + 1
	character:SetAttribute(SERIAL, serial)
	markBare(character)
	-- (every screen hears that the clothes are about to go BEFORE they go: sent together, the clothes were gone a frame
	-- before the news, and the body stood bare for it, Studio 2026-12-23, 2 frames in 16 changes)
	task.wait(CLEAR_NOTICE)
	FarBody.clear(character)
	for _, child in ipairs(character:GetChildren()) do
		if child.Name == ClothesConfig.FolderName or child.Name == ClothesConfig.OldFolderName then
			child:Destroy()
		end
	end
	-- (should no dress follow, the body is not kept out of sight for good)
	task.delay(BARE_MAX, function()
		if character.Parent ~= nil and character:GetAttribute(SERIAL) == serial then
			character:SetAttribute(ClothesConfig.BareAttribute, nil)
		end
	end)
end

--[[
	Every piece `want` asks for, fitted and built for the body `t` and put on `character`, in a new folder that is not
	in the world yet. Yields. Returns the folder (nil when the clothes could not be made, or `alive` says the request
	was overtaken) and the colour the legs and the arms take under the cloth (joggers, a long sleeve), if any.
	With no `character` (MuscleWear.warm) the pieces are only made, so the next dress of that body finds them ready.
]]
local function make(character: Model?, t: MuscleBody.Templates, coach: any, classKg: number, want: Want,
	alive: () -> boolean): (Folder?, Color3?, Color3?)
	local jointAt = jointPlaces(t)
	if jointAt == nil then
		return nil, nil, nil
	end
	local function attach(part: MeshPart, centre: Vector3, anchor: string, joints: { string }?, helpers: any?): boolean
		if character == nil then
			return true
		end
		return MuscleGear.attach(character, part, centre, t.rest, anchor, joints, helpers)
	end
	local body = t.body.Name
	local cut = if want.cut == "singlet" then "singlet" elseif want.cut == "joggers" then "joggers" else "shorts"
	-- (a coach: his torso's own width against the class body)
	local spec = if typeof(coach) == "string" then CoachBodyConfig.Bodies[coach] else nil
	local width = MuscleBody.classSize(classKg).X
		* (if spec then spec.torsoWidth * spec.scale / (classKg / 59) ^ 0.14 else 1)
	local fitted: MuscleGearFit.Fitted? = fitOnce(body .. "|" .. cut, function()
		local seat = MuscleGearFit.singlet(t.body, t.rest, jointAt, width, cut, if spec then spec.legEase else nil)
		local hems = if seat then seat.hems else nil
		if seat == nil or hems == nil then
			return seat
		end
		-- JOGGERS: the seat and a long leg each side, sewn into one piece (one MeshPart to draw)
		local parts: { MuscleGear.Fit } = { { piece = seat.singlet, joints = seat.joints, helpers = seat.helpers } }
		local rims: { { number } } = {}
		for _, side in ipairs({ "Left", "Right" }) do
			local leg = MuscleGearLimbs.knee(t.body, t.rest, t.joints :: any, side, "pant", hems[side])
			if leg == nil or leg.rim == nil then
				-- (never bare legs: the seat alone is worn, a pair of plain shorts)
				warn("[MuscleWear] no jogger leg for " .. side .. " on " .. body)
				return seat
			end
			table.insert(parts, { piece = leg.piece, joints = leg.joints, helpers = leg.helpers })
			table.insert(rims, leg.rim)
		end
		local piece, joints, helpers, starts = MuscleGear.join(parts)
		local seatPoints = #seat.singlet.points // 3
		for k, side in ipairs({ "Left", "Right" }) do
			-- (the seat's hem ring: its own points nearest the ring's places)
			local hemIds: { number } = {}
			for _, at in ipairs(hems[side]) do
				local best, bestD = 0, math.huge
				for id = 0, seatPoints - 1 do
					local d = (Vector3.new(piece.points[id * 3 + 1], piece.points[id * 3 + 2], piece.points[id * 3 + 3]) - at).Magnitude
					if d < bestD then
						best, bestD = id, d
					end
				end
				if hemIds[#hemIds] ~= best and hemIds[1] ~= best then
					table.insert(hemIds, best)
				end
			end
			local rim = table.create(#rims[k], 0)
			for i, id in ipairs(rims[k]) do
				rim[i] = id + starts[k + 1]
			end
			MuscleGear.sew(piece, hemIds, rim, "Main")
			task.wait()
		end
		return { singlet = piece, joints = joints, helpers = helpers }
	end)
	-- (a tank is not drawn under a singlet: it would only show as slivers at the singlet's own edges)
	local top = want.top
	if top and top.style == "Tank" and cut == "singlet" then
		top = nil
	end
	local beltClear = if cut == "singlet" or top then BELT_CLEAR_CLOTH else BELT_CLEAR_BARE
	-- (a coach's own belt clearance: on his straightened sides the singlet stands further out, CoachBodyConfig beltClear)
	local coachSpec = if typeof(coach) == "string" then CoachBodyConfig.Bodies[coach] else nil
	if coachSpec and coachSpec.beltClear then
		beltClear = coachSpec.beltClear
	end
	local belt: MuscleGearFit.FittedPiece? = nil
	if want.belt then
		belt = fitOnce(string.format("%s|belt%.3f", body, beltClear), function()
			return MuscleGearFit.belt(t.body, t.rest, jointAt, beltClear)
		end)
	end
	if fitted == nil or not alive() then
		return nil, nil, nil
	end
	-- The plain shirt's body (2026-12-22), fitted before the shorts are drawn: it is laid on them, and says which part of
	-- them it hides (that part is not drawn, so it can never come through the shirt).
	local topStyle = if top and (top.style == "LongSleeve" or top.style == "Tank") then top.style else "Tee"
	local topMode = if cut == "singlet" then "under" elseif want.belt then "belted" else "loose"
	local topKey = string.format("%s|top%s%s%s", body, if topStyle == "Tank" then "Tank" else "Crew", topMode, cut)
	local fittedTop: MuscleGearFit.Fitted? = nil
	if top and not want.benchShirt then
		fittedTop = fitOnce(topKey, function()
			return MuscleGearFit.top(t.body, t.rest, jointAt, width, topStyle, topMode, fitted)
		end)
		if not alive() then
			return nil, nil, nil
		end
	end
	local tucked = if fittedTop then fittedTop.bottoms else nil
	local lower = if tucked then tucked else fitted.singlet
	local folder = Instance.new("Folder")
	folder.Name = ClothesConfig.FolderName
	-- (an all-over print, the TTT singlet 2026-12-19: the cloth itself carries the picture; its printed colours are built
	--  white so the picture shows true, the trims keep theirs)
	local wrap = if want.print and want.print.mode == "wrap" and cut == "singlet" and t.rest.UpperTorso then want.print else nil
	local skins = want.skins or {}
	local singletSkin = if cut == "singlet" and t.rest.UpperTorso then MuscleSkin.of(skins.Singlet) else nil
	-- (a skinned singlet's rocks stop at the belt worn over it)
	local underBelt: { number }? = nil
	-- (a dress is drawn round the place of a belt, worn or not)
	local gown = if singletSkin then singletSkin.gown else nil
	local waistBelt = belt
	if gown and waistBelt == nil then
		waistBelt = fitOnce(string.format("%s|belt%.3f", body, beltClear), function()
			return MuscleGearFit.belt(t.body, t.rest, jointAt, beltClear)
		end)
	end
	if singletSkin and waistBelt then
		local low, high = math.huge, -math.huge
		for i = 2, #waistBelt.points, 3 do
			low, high = math.min(low, waistBelt.points[i]), math.max(high, waistBelt.points[i])
		end
		underBelt = { low - 0.02, high + 0.02 }
	end
	local cloth, centre = copyOf(string.format("%s|%s|%s%s%s|%s%s", body, cut, hex(want.main), hex(want.panel), hex(want.piping),
		if singletSkin then skins.Singlet .. (if underBelt then "Belted" else "") elseif wrap then wrap.image else "", if tucked then topKey else ""), function()
		if singletSkin then
			local chest = t.rest.UpperTorso
			return MuscleSkin.build(lower, singletSkin, "Singlet", { Main = want.main, Panel = want.panel, Piping = want.piping },
				{ at = chest.Position, down = -chest.UpVector, front = chest.LookVector,
				outer = chest.RightVector }, fitted.joints, MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers), underBelt)
		end
		if wrap then
			local part, at = MuscleGear.build(fitted.singlet, { Main = Color3.new(1, 1, 1), Panel = Color3.new(1, 1, 1),
				Piping = want.piping }, fitted.joints, MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers),
				MuscleGear.wrapUV(fitted.singlet, t.rest.UpperTorso, { Main = true, Panel = true }, wrap))
			if part then
				part.TextureContent = Content.fromUri(wrap.image)
			end
			return part, at
		end
		return MuscleGear.build(lower, { Main = want.main, Panel = want.panel, Piping = want.piping }, fitted.joints,
			MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers))
	end)
	if cloth == nil or not alive() then
		if cloth then
			cloth:Destroy()
		end
		return nil, nil, nil
	end
	cloth.Name = if cut == "singlet" then "MuscleSinglet" elseif cut == "joggers" then "MuscleJoggers" else "MuscleShorts"
	if cut == "joggers" then
		cloth.Material = COTTON
	end
	if not attach(cloth, centre, "LowerTorso", fitted.joints, fitted.helpers) then
		cloth:Destroy()
		return nil, nil, nil
	end
	cloth.Parent = folder
	-- A PART OF A DRESS (MuscleGown): made once for a body, then copied.
	-- (`clear`: how much of what is under it shows through)
	local function gownPiece(name: string, anchor: string, joints: { string }, plain: Color3, build: () -> MuscleGown.Made?, helpers: any?, clear: number?)
		local skin = singletSkin
		if skin == nil or gown == nil or not alive() then
			return
		end
		local part, partCentre = copyOf(string.format("%s|%s|%s|%s", body, cut, skins.Singlet, name), function(): (MeshPart?, Vector3)
			local ok, made = pcall(build)
			if not ok then
				warn("[MuscleWear] " .. name .. " failed: " .. tostring(made))
				return nil, Vector3.zero
			elseif made == nil then
				return nil, Vector3.zero
			end
			return MuscleSkin.dress(made :: MuscleGown.Made, skin, gown.look, plain, joints, MuscleGear.bindPlaces(joints, t.rest, helpers))
		end)
		if part then
			part.Name = name
			part.Transparency = clear or 0
			if attach(part, partCentre, anchor, joints, helpers) then
				part.Parent = folder
			else
				part:Destroy()
			end
		end
	end
	local chestAt = t.rest.UpperTorso
	local chestFrame = if chestAt then { at = chestAt.Position, down = -chestAt.UpVector, front = chestAt.LookVector, outer = chestAt.RightVector } else nil
	if gown and gown.skirt and chestFrame and underBelt then
		local skirtJoints = { "LowerTorso", "RightUpperLeg", "LeftUpperLeg" }
		local band = underBelt
		gownPiece("MuscleSkirt", "LowerTorso", skirtJoints, (singletSkin :: any).plain.Skirt or want.main, function()
			return MuscleGown.skirt(fitted.singlet, skirtJoints, chestFrame, band, gown, jointAt.LeftHip)
		end)
	end
	-- The chest print (2026-12-19): a thin printed copy of the singlet's front, on the same joints (MuscleGear.buildPrint).
	local printSpec = want.print
	local chestRest = t.rest.UpperTorso
	local chestPiece = t.body:FindFirstChild("UpperTorso")
	if printSpec and printSpec.mode ~= "wrap" and cut == "singlet" and chestRest and chestPiece and chestPiece:IsA("BasePart") then
		local chestSize = chestPiece.Size
		local printed, printCentre = copyOf(string.format("%s|print|%s", body, printSpec.image), function()
			return MuscleGear.buildPrint(fitted.singlet, "Main", chestRest, chestSize, printSpec, fitted.joints,
				MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers))
		end)
		if printed then
			printed.TextureContent = Content.fromUri(printSpec.image)
			if attach(printed, printCentre, "LowerTorso", fitted.joints, fitted.helpers) then
				printed.Parent = folder
			else
				printed:Destroy()
			end
		end
	end
	if belt and want.belt then
		local c = want.belt
		local lever = c.Lever or BELT_FALLBACK.Lever
		local palette = {
			Outer = c.Outer or BELT_FALLBACK.Outer, Lining = c.Lining or BELT_FALLBACK.Lining,
			Stitch = c.Stitch or BELT_FALLBACK.Stitch, Lever = lever, Holes = BELT_HOLES,
			Bright = lever:Lerp(Color3.new(1, 1, 1), 0.35), Badge = BELT_BADGE,
		}
		local fittedBelt = belt
		local beltSkin = MuscleSkin.of(skins.Belt)
		local part, beltCentre = copyOf(string.format("%s|belt%.3f|%s%s%s%s%s", body, beltClear, hex(palette.Outer),
			hex(palette.Lining), hex(palette.Stitch), hex(palette.Lever), if beltSkin then skins.Belt else ""), function()
			if beltSkin then
				local hips = t.rest.LowerTorso
				return MuscleSkin.build(fittedBelt, beltSkin, "Belt", palette, { at = hips.Position,
					down = -hips.UpVector, front = hips.LookVector, outer = hips.RightVector })
			end
			return MuscleGear.build(fittedBelt, palette)
		end)
		if part then
			part.Name = "MuscleBelt"
			if attach(part, beltCentre, fittedBelt.on) then
				part.Parent = folder
			else
				part:Destroy()
			end
		end
	end
	-- The limb gear (MuscleGearLimbs): one fit per body, side and kind, one built piece per fit and colours.
	-- (`skinned`: the skin's band, for a piece that can wear one)
	local function limb(name: string, fitKey: string, make: () -> any, palette: { [string]: Color3 }, anchor: string,
		material: Enum.Material?, skinned: string?)
		local cloth = fitOnce(body .. "|" .. fitKey, make)
		if cloth == nil or not alive() then
			return
		end
		local names = {}
		for key, colour in pairs(palette) do
			table.insert(names, key .. hex(colour))
		end
		table.sort(names)
		local skin = if skinned and cloth.frame then MuscleSkin.of(skins[skinned]) else nil
		if skin then
			table.insert(names, skins[skinned :: string])
		end
		local part, limbCentre = copyOf(body .. "|" .. fitKey .. "|" .. table.concat(names), function()
			if skin then
				return MuscleSkin.build(cloth.piece, skin, skinned :: string, palette,
					cloth.frame, cloth.joints, MuscleGear.bindPlaces(cloth.joints, t.rest, cloth.helpers))
			end
			return MuscleGear.build(cloth.piece, palette, cloth.joints, MuscleGear.bindPlaces(cloth.joints, t.rest, cloth.helpers))
		end)
		if part then
			part.Name = name
			if material then
				part.Material = material
			end
			if attach(part, limbCentre, anchor, cloth.joints, cloth.helpers) then
				part.Parent = folder
			else
				part:Destroy()
			end
		end
	end
	local knees = want.knees
	if knees and cut == "joggers" then
		knees = nil -- (knee sleeves and wraps go on the bare knee: under the joggers they are not seen)
	end
	if knees then
		local kind = if knees.kind == "wrap" then "wrap" else "sleeve"
		local c = knees.colours
		local body0 = c.Body or Color3.fromRGB(22, 22, 24)
		-- (Edge: each knee-wrap turn's dark edge, the body colour in shadow)
		local palette = { Body = body0, Stripes = c.Stripes or body0, Accent = c.Accent or c.Patch or c.Stripes or body0,
			Edge = body0:Lerp(Color3.new(0, 0, 0), 0.55) }
		for _, side in ipairs({ "Left", "Right" }) do
			limb(side .. (if kind == "wrap" then "KneeWrap" else "KneeSleeve"), "knee" .. kind .. side, function()
				return MuscleGearLimbs.knee(t.body, t.rest, t.joints :: any, side, kind)
			end, palette, side .. "UpperLeg", nil, "Knees")
		end
	end
	local wrists = want.wrists
	if wrists then
		local body0 = wrists.Body or Color3.fromRGB(22, 22, 24)
		-- (a turn's edge: a shade off the cloth, lighter on a dark wrap, darker on a light one)
		local _h, _s, light = body0:ToHSV()
		local palette = { Body = body0, Stripes = wrists.Stripes or body0, Tail = wrists.Tail or body0,
			Seam = body0:Lerp(if light < 0.4 then Color3.new(1, 1, 1) else Color3.new(), if light < 0.4 then 0.08 else 0.22) }
		for _, side in ipairs({ "Left", "Right" }) do
			limb(side .. "WristWrap", "wrist" .. side, function()
				return MuscleGearLimbs.wrist(t.body, t.rest, t.joints :: any, side)
			end, palette, side .. "LowerArm", nil, "Wrists")
		end
	end
	-- The bench shirt (2026-12-12): its body fitted like the singlet (MuscleGearFit.benchShirt), its sleeves like the
	-- limb gear (MuscleGearLimbs.shirtSleeve).
	local shirt = want.benchShirt
	if shirt then
		-- (ONE SOLID COLOUR, user 2026-12-12, said twice: the opening's binding and the cuffs are the same colour too,
		--  read only by their shape)
		local main = shirt.Body or Color3.fromRGB(240, 120, 24)
		local trim = main
		local fittedShirt: MuscleGearFit.Fitted? = fitOnce(body .. "|benchshirt", function()
			return MuscleGearFit.benchShirt(t.body, t.rest, jointAt, MuscleBody.classSize(classKg).X)
		end)
		if fittedShirt and alive() then
			local fs = fittedShirt
			local part, shirtCentre = copyOf(string.format("%s|benchshirt|%s", body, hex(main)), function()
				return MuscleGear.build(fs.singlet, { Body = main, Trim = trim }, fs.joints,
					MuscleGear.bindPlaces(fs.joints, t.rest, fs.helpers))
			end)
			if part then
				part.Name = "MuscleBenchShirt"
				if attach(part, shirtCentre, "LowerTorso", fs.joints, fs.helpers) then
					part.Parent = folder
				else
					part:Destroy()
				end
			end
		end
		local sleeves = { Shoulder = main, Trim = trim }
		for _, side in ipairs({ "Left", "Right" }) do
			limb(side .. "BenchShirtSleeve", "shirtsleeve" .. side, function()
				return MuscleGearLimbs.shirtSleeve(t.body, t.rest, t.joints :: any, side)
			end, sleeves, side .. "UpperArm")
		end
	end
	-- The plain shirt (2026-12-22): its body fitted like the bench shirt's (MuscleGearFit.top), its sleeves like the
	-- limb gear (MuscleGearLimbs.sleeve). Not under a bench shirt (the caller leaves it out then).
	if top and not shirt then
		local style = topStyle
		local palette = { Body = top.main, Trim = top.trim }
		if fittedTop and alive() then
			local ft = fittedTop
			local part, topCentre = copyOf(string.format("%s|%s%s%s", topKey, hex(top.main), hex(top.trim), if gown then skins.Singlet else ""), function()
				if gown and gown.sleeves and singletSkin and chestFrame then
					return MuscleSkin.dress(MuscleGown.cover(ft.singlet, chestFrame, gown.rects.Blouse, {}), singletSkin, gown.look, gown.blouse.main, ft.joints,
						MuscleGear.bindPlaces(ft.joints, t.rest, ft.helpers))
				end
				return MuscleGear.build(ft.singlet, palette, ft.joints, MuscleGear.bindPlaces(ft.joints, t.rest, ft.helpers))
			end)
			if part then
				part.Name = "MuscleTop"
				part.Material = COTTON
				if attach(part, topCentre, "LowerTorso", ft.joints, ft.helpers) then
					part.Parent = folder
				else
					part:Destroy()
				end
			end
			local onIt = top.print
			if onIt and chestRest and chestPiece and chestPiece:IsA("BasePart") then
				local chestSize = chestPiece.Size
				for way, turned in ipairs({ CFrame.identity, CFrame.Angles(0, math.pi, 0) }) do
					local printed, printCentre = copyOf(string.format("%s|topprint%d|%s", topKey, way, onIt.image), function()
						return MuscleGear.buildPrint(ft.singlet, "Body", chestRest * turned, chestSize, onIt, ft.joints,
							MuscleGear.bindPlaces(ft.joints, t.rest, ft.helpers))
					end)
					if printed then
						printed.TextureContent = Content.fromUri(onIt.image)
						-- (the picture has the shirt's own colour behind its letters: a mesh's picture has no see-through)
						printed.Color, printed.Material = Color3.new(1, 1, 1), COTTON
						if attach(printed, printCentre, "LowerTorso", ft.joints, ft.helpers) then
							printed.Parent = folder
						else
							printed:Destroy()
						end
					end
				end
			end
		end
		if gown and gown.sleeves then
			for _, side in ipairs({ "Left", "Right" }) do
				local long = gown.sleeves == "Long"
				local style_ = if long then "LongSleeve" else "Tee"
				local sleeve = fitOnce(body .. "|sleeve" .. style_ .. side, function()
					return MuscleGearLimbs.sleeve(t.body, t.rest, t.joints :: any, side, style_)
				end)
				if sleeve and long then
					-- (see-through, it ends just inside the wrist wrap: over the wrap, the wrap's own pattern showed in it)
					local ends: number? = nil
					local wrap = if want.wrists then fitOnce(body .. "|wrist" .. side, function()
						return MuscleGearLimbs.wrist(t.body, t.rest, t.joints :: any, side)
					end) else nil
					if wrap then
						local first = math.huge
						for i = 1, #wrap.piece.points, 3 do
							first = math.min(first, (Vector3.new(wrap.piece.points[i], wrap.piece.points[i + 1], wrap.piece.points[i + 2]) - sleeve.frame.at):Dot(sleeve.frame.down))
						end
						ends = first + 0.14
					end
					gownPiece(side .. "Sleeve", side .. "UpperArm", sleeve.joints, gown.blouse.main, function()
						return MuscleGown.cover(sleeve.piece, sleeve.frame, gown.rects.Satin, { Trim = gown.spots.Gold }, nil, nil, ends)
					end, sleeve.helpers, gown.sheer)
				elseif sleeve and gown.sleeves ~= "Puff" then
					gownPiece(side .. "Sleeve", side .. "UpperArm", sleeve.joints, gown.blouse.main, function()
						return MuscleGown.cap(sleeve.piece, sleeve.frame, gown, gown.sleeves :: string)
					end)
				elseif sleeve then
					gownPiece(side .. "Sleeve", side .. "UpperArm", sleeve.joints, gown.blouse.main, function()
						return MuscleGown.puff(sleeve.piece, sleeve.frame, gown)
					end)
				end
			end
			if gown.collar and fittedTop then
				local ft = fittedTop
				gownPiece("MuscleCollar", "UpperTorso", { "UpperTorso" }, gown.blouse.main, function()
					return MuscleGown.collar(ft.singlet, jointAt.Neck, gown)
				end)
			end
		elseif style ~= "Tank" then
			for _, side in ipairs({ "Left", "Right" }) do
				limb(side .. "Sleeve", "sleeve" .. style .. side, function()
					return MuscleGearLimbs.sleeve(t.body, t.rest, t.joints :: any, side, style)
				end, palette, side .. "UpperArm", COTTON)
			end
		end
	end
	-- The sneakers (2026-12-22): one piece a foot, riding the foot, with a hidden heel cup riding the shin
	-- (MuscleGearLimbs.shoe).
	local shoes = want.shoes
	if shoes then
		local upper = shoes.Upper or Color3.fromRGB(232, 232, 228)
		local palette = { Upper = upper, Sole = shoes.Sole or Color3.fromRGB(236, 234, 228),
			Trim = shoes.Trim or upper:Lerp(Color3.new(0, 0, 0), 0.25), Lace = shoes.Lace or Color3.fromRGB(236, 234, 228) }
		for _, side in ipairs({ "Left", "Right" }) do
			local shoe: MuscleGearLimbs.Stiff? = fitOnce(body .. "|shoe" .. side, function()
				return MuscleGearLimbs.shoe(t.body, t.rest, t.joints :: any, side)
			end)
			if shoe and gown and gown.boots then
				gownPiece(side .. "Sneaker", shoe.on, shoe.joints, (singletSkin :: any).plain.Boots or upper, function()
					return MuscleGown.boot(shoe.piece, MuscleGearLimbs.around(t.body, t.rest, side .. "LowerLeg"), gown)
				end)
			elseif shoe and alive() then
				local fittedShoe = shoe
				local part, shoeCentre = copyOf(string.format("%s|shoe%s|%s%s%s%s", body, side, hex(palette.Upper), hex(palette.Sole),
					hex(palette.Trim), hex(palette.Lace)), function()
					return MuscleGear.build(fittedShoe.piece, palette, fittedShoe.joints,
						MuscleGear.bindPlaces(fittedShoe.joints, t.rest, nil))
				end)
				if part then
					part.Name = side .. "Sneaker"
					if attach(part, shoeCentre, fittedShoe.on, fittedShoe.joints, nil) then
						part.Parent = folder
					else
						part:Destroy()
					end
				end
			end
		end
	end
	-- (what the props are laid on: the garment itself, a shirt over it, the belt, the coat)
	local surfaces: WornProps.Points = { lower.points }
	if fittedTop and fittedTop.singlet then
		table.insert(surfaces, fittedTop.singlet.points)
	end
	if belt then
		table.insert(surfaces, belt.points)
	end
	-- The coat (MuscleCoat): over all of it, from the loose long-sleeved shirt's own fit.
	local coat = want.coat
	if coat then
		local coatSkin = MuscleSkin.of(coat.skin)
		local fittedCoat: MuscleCoat.Coat? = fitOnce(string.format("%s|coat%s%s%s%s", body, cut, if belt then "belt" else "",
			if singletSkin then "thick" else "", coat.cut or ""), function(): any
			local shell = MuscleGearFit.top(t.body, t.rest, jointAt, width, "LongSleeve", "loose", nil)
			local sleeves: { [string]: any } = {}
			local arms: { [string]: { Vector3 } } = {}
			for _, side in ipairs({ "Left", "Right" }) do
				sleeves[side] = MuscleGearLimbs.sleeve(t.body, t.rest, t.joints :: any, side, "LongSleeve")
				local places = {}
				for k, pair in ipairs({ { "Shoulder", "UpperArm" }, { "Elbow", "LowerArm" }, { "Wrist", "Hand" } }) do
					local rest, info = t.rest[side .. pair[2]], (t.joints :: any)[side .. pair[1]]
					if rest and info then
						places[k] = rest.Position + info.inChild
					end
				end
				arms[side] = places
			end
			if shell == nil or sleeves.Left == nil or sleeves.Right == nil or #arms.Left < 3 or #arms.Right < 3 then
				return nil
			end
			local under = { { points = lower.points, past = if singletSkin then 0.09 else 0.01 } }
			if belt then
				local beltSkin = MuscleSkin.of(skins.Belt) -- (a set's own belt is no thicker than a plain one)
				table.insert(under, { points = belt.points, past = if beltSkin and beltSkin.belt == nil then 0.09 else 0.01 })
			end
			return MuscleCoat.fit({ piece = shell.singlet, joints = shell.joints, helpers = shell.helpers }, sleeves :: any, jointAt, arms,
				under, MuscleCoat.skin(t.body, t.rest, { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }), coat.cut)
		end)
		if fittedCoat and alive() then
			local fc = fittedCoat
			local palette = { Main = coat.main, Lining = coat.lining, Rope = coat.rope }
			local part, coatCentre = copyOf(string.format("%s|coat%s|%s%s%s%s", body, cut .. (if belt then "belt" else ""), hex(coat.main),
				hex(coat.lining), hex(coat.rope), (if coatSkin then coat.skin :: string else "") .. (coat.cut or "")), function()
				local binds = MuscleGear.bindPlaces(fc.joints, t.rest, fc.helpers)
				if coatSkin and coatSkin.coat then
					return MuscleSkin.cloth(fc.piece, coatSkin, coatSkin.coat, palette, 2, fc.joints, binds)
				end
				return MuscleGear.build(fc.piece, palette, fc.joints, binds)
			end)
			if part then
				part.Name = "MuscleCoat"
				part.Material = COTTON
				part.DoubleSided = true
				part:SetAttribute("Tuck", true)
				table.insert(surfaces, fc.piece.points)
				if attach(part, coatCentre, "LowerTorso", fc.joints, fc.helpers) then
					part.Parent = folder
				else
					part:Destroy()
				end
			end
		end
	end
	if character then
		WornProps.ownHead(character, want.props)
	end
	if character and want.props and #want.props > 0 then
		WornProps.dress(character, folder, want.props, surfaces, t.rest, jointAt.Waist.Y, jointAt.Neck.Y)
	end
	if not alive() then
		folder:Destroy()
		return nil, nil, nil
	end
	return folder, if cut == "joggers" then want.main else nil,
		if top and not shirt and top.style == "LongSleeve" and gown == nil then top.main else nil -- (under a sheer sleeve: her own skin)
end

--[[
	Makes, ahead of time, the clothes `character` was last asked to wear for the body `t` (of weight class `classKg`)
	it is about to be given, so the dress that follows the swap finds every piece ready and the lifter is out of sight
	only for the moment its new pieces take to draw (LifterBodyService.regrow). Yields; puts nothing on anyone.
]]
function MuscleWear.warm(character: Model, t: MuscleBody.Templates, classKg: number)
	local want = lastWant[character]
	if want == nil then
		return
	end
	local ok, folder = pcall(make, nil, t, nil, classKg, want, function()
		return true
	end)
	if ok and folder then
		(folder :: Folder):Destroy()
	elseif not ok then
		warn("[MuscleWear] warm failed: " .. tostring(folder))
	end
end

--[[
	Makes, ahead of time, the pieces of `want` for the body `character` has now, and puts nothing on anyone: gear with modes
	(LifterBodyService, GearModes) changes at the bar at once instead of after seconds of fitting. Yields.
]]
local function makeAhead(character: Model, want: Want): Folder?
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local classKg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local t = if typeof(levels) == "Vector3" and typeof(classKg) == "number" then MuscleBody.templatesFor(levels.X, levels.Y, levels.Z, classKg) else nil
	if t == nil then
		return nil
	end
	MuscleBody.letPlayersFirst()
	local ok, folder = pcall(make, nil, t, nil, classKg, want, function()
		return character.Parent ~= nil and lastWant[character] ~= nil
	end)
	if ok and folder then
		return folder
	elseif not ok then
		warn("[MuscleWear] prepare failed: " .. tostring(folder))
	end
	return nil
end
function MuscleWear.prepare(character: Model, want: Want)
	local folder = makeAhead(character, want)
	if folder then
		folder:Destroy()
	end
end

-- The same for clothes that will be needed at one exact moment (ClothesConfig.AheadFolderName): the pieces are also sent to the
-- players' games now, and stay there until the next ones or until `character` is gone.
local ahead: { [Model]: { folder: Folder, want: Want, asked: number } } = {}
local function putAhead(character: Model, want: Want, asked: number)
	local folder = makeAhead(character, want)
	local player = Players:GetPlayerFromCharacter(character)
	if folder == nil then
		return
	elseif player == nil or character.Parent == nil then
		folder:Destroy()
		return
	end
	local all = ReplicatedStorage:FindFirstChild(ClothesConfig.AheadFolderName)
	if all == nil then
		all = Instance.new("Folder")
		;(all :: Instance).Name = ClothesConfig.AheadFolderName
		;(all :: Instance).Parent = ReplicatedStorage
	end
	-- (only the cloth itself: nothing in it is worn)
	local sent: { [any]: boolean } = {}
	for _, piece in ipairs(folder:GetChildren()) do
		local made = piece:GetAttribute(MADE)
		if made == nil or not piece:IsA("MeshPart") then
			piece:Destroy()
		else
			piece:ClearAllChildren()
			piece.Anchored = true
			sent[made] = true
		end
	end
	local before = ahead[character]
	if before then
		local same = #before.folder:GetChildren() == #folder:GetChildren()
		for _, piece in ipairs(before.folder:GetChildren()) do
			same = same and sent[piece:GetAttribute(MADE)] == true
		end
		before.want = want
		if same then
			folder:Destroy()
			return
		end
		before.folder:Destroy()
	else
		character.Destroying:Once(function()
			local last = ahead[character]
			ahead[character] = nil
			if last then
				last.folder:Destroy()
			end
		end)
	end
	ahead[character] = { folder = folder, want = want, asked = asked }
	folder.Name = tostring(player.UserId)
	folder.Parent = all
end
function MuscleWear.sendAhead(character: Model, want: Want)
	putAhead(character, want, 0)
end
-- The player's own game says that `names` of those never reached it: made anew, a few times at most.
local AHEAD_AGAIN = 4
function MuscleWear.aheadAgain(character: Model, names: { string })
	local have = ahead[character]
	if have == nil or have.asked >= AHEAD_AGAIN then
		return
	end
	local any = false
	for _, name in ipairs(names) do
		local piece = have.folder:FindFirstChild(name)
		local made = piece and piece:GetAttribute(MADE)
		if typeof(made) == "number" then
			any = true
			-- (no key any more: made so long ago that it is out of the store, and it is built anew anyway)
			local key = madeKeys[made]
			if key then
				built.forget(key)
			end
		end
	end
	if any then
		putAhead(character, have.want, have.asked + 1)
	end
end

--[[
	A player's game says that `names`, pieces of `character`'s outfit, never reached it (MuscleWearGate). A mesh made while
	the game runs is sent once, and very rarely it is lost on the way: the piece is there but nothing is drawn, a lifter with
	no singlet for as long as they wear it (Studio 2026-12-25, one time in about twenty just after joining). Copies of it
	are lost with it, so those pieces are made anew and the outfit is put on again.
	A body is redressed at most once in AGAIN_EVERY seconds, whoever asks. Returns whether it was.
]]
local AGAIN_EVERY = 6
local lastAgain: { [Model]: number } = {}
function MuscleWear.again(character: Model, names: { string }): boolean
	local want = lastWant[character]
	local folder = character:FindFirstChild(ClothesConfig.FolderName)
	if want == nil or folder == nil then
		return false
	end
	local now = os.clock()
	if now - (lastAgain[character] or -math.huge) < AGAIN_EVERY then
		return false
	end
	local any = false
	for _, name in ipairs(names) do
		local piece = folder:FindFirstChild(name)
		local made = piece and piece:GetAttribute(MADE)
		if typeof(made) == "number" then
			any = true
			-- (no key any more: made so long ago that it is out of the store, and it is built anew anyway)
			local key = madeKeys[made]
			if key then
				built.forget(key)
			end
		end
	end
	if not any then
		return false
	end
	if lastAgain[character] == nil then
		character.Destroying:Once(function()
			lastAgain[character] = nil
		end)
	end
	lastAgain[character] = now
	task.spawn(MuscleWear.dress, character, want)
	return true
end

local oldUntil: { [Instance]: { ends: number, last: number } } = {}
local function keepOld(character: Model, old: Instance)
	local now = os.clock()
	for _, other in ipairs(character:GetChildren()) do
		local time = oldUntil[other]
		if time then
			time.ends = math.min(now + OLD_KEEP, time.last)
		end
	end
	local time = { ends = now + OLD_KEEP, last = now + OLD_KEEP_MOST }
	oldUntil[old] = time
	task.spawn(function()
		while old.Parent ~= nil and os.clock() < time.ends do
			task.wait(math.max(time.ends - os.clock(), 0.05))
		end
		oldUntil[old] = nil
		old:Destroy()
	end)
end

function MuscleWear.dress(character: Model, want: Want): boolean
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local classKg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	if typeof(levels) ~= "Vector3" or typeof(classKg) ~= "number" then
		return false
	end
	local serial = ((character:GetAttribute(SERIAL) :: number?) or 0) + 1
	character:SetAttribute(SERIAL, serial)
	if lastWant[character] == nil then
		character.Destroying:Once(function()
			lastWant[character] = nil
		end)
	end
	lastWant[character] = want
	-- (no clothes on yet: out of sight on every screen until these are on, MuscleWearGate)
	if character:FindFirstChild(ClothesConfig.FolderName) == nil then
		markBare(character)
	end
	-- (at once, before any fitting: the hips are never skin while the cloth is being made)
	local hips = character:FindFirstChild("LowerTorso")
	if hips and hips:IsA("BasePart") then
		if hips:GetAttribute(SKIN) == nil then
			hips:SetAttribute(SKIN, hips.Color)
		end
		hips.Color = want.main
	end
	local function alive(): boolean
		return character.Parent ~= nil and character:GetAttribute(SERIAL) == serial
	end
	-- (a coach on his own muscle body is fitted on that body: CoachBodyConfig)
	local coach = character:GetAttribute(CoachBodyConfig.Attribute)
	local t = if typeof(coach) == "string" then MuscleBody.coachTemplates(coach)
		else MuscleBody.templatesFor(levels.X, levels.Y, levels.Z, classKg)
	local folder: Folder?, legs: Color3?, arms: Color3? = nil, nil, nil
	if t then
		-- (a player's own clothes, and those of the people a new player sees first, before everybody else's: MuscleBody.rush)
		if Players:GetPlayerFromCharacter(character) or character:GetAttribute(ClothesConfig.FirstAttribute) == true then
			MuscleBody.rush()
			local ok, a, b, c = pcall(make, character, t, coach, classKg, want, alive)
			MuscleBody.rushDone()
			if not ok then
				error(a, 0)
			end
			folder, legs, arms = a, b, c
		else
			MuscleBody.letPlayersFirst()
			folder, legs, arms = make(character, t, coach, classKg, want, alive)
		end
	end
	if folder == nil then
		-- (not dressed: the body shows as it is, unless a later request has taken over. A figure of the game's stays out of sight
		-- until its caller's next try: the Gym Owner stood bare for seconds on a fresh server, user 2026-12-28)
		if character:GetAttribute(SERIAL) == serial and Players:GetPlayerFromCharacter(character) then
			character:SetAttribute(ClothesConfig.BareAttribute, nil)
		end
		return false
	end
	-- THE OUTFIT BEING REPLACED STAYS ON A LITTLE LONGER (see the top of this file): renamed, never copied (a mirror, a
	-- menu's preview), and removed after OLD_KEEP seconds. Each player's own game takes it out of sight in the same
	-- frame it shows the new one.
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old.Name = ClothesConfig.OldFolderName
		old.Archivable = false
		keepOld(character, old)
	end
	-- (the legs under joggers and the arms under a long sleeve take the cloth's colour; every other time they get their
	--  skin back: see LEGS above. The skin comes back AT ONCE, hidden under the outfit still on; a new colour goes on
	--  only TINT_AFTER seconds later when clothes were replaced, or the legs stood painted in the joggers' colour under
	--  the old shorts for the moment the joggers take to draw)
	local function tint(names: { string }, colour: Color3?)
		for _, name in ipairs(names) do
			local piece = character:FindFirstChild(name)
			if piece and piece:IsA("BasePart") then
				if colour then
					if piece:GetAttribute(SKIN) == nil then
						piece:SetAttribute(SKIN, piece.Color)
					end
					piece.Color = colour
				else
					local skin = piece:GetAttribute(SKIN)
					if typeof(skin) == "Color3" then
						piece.Color = skin
						piece:SetAttribute(SKIN, nil)
					end
				end
			end
		end
	end
	for _, pair in ipairs({ { LEGS, legs }, { ARMS, arms } } :: { { any } }) do
		local names, colour = pair[1], pair[2]
		if colour == nil or old == nil then
			tint(names, colour)
		else
			task.delay(TINT_AFTER, function()
				if alive() then
					tint(names, colour)
				end
			end)
		end
	end
	-- (what belongs to it, for every screen to wait for: ClothesConfig.PiecesAttribute)
	local function tell()
		local names = {}
		for _, p in ipairs(folder:GetChildren()) do
			if p:IsA("MeshPart") and p:GetAttribute("Solid") ~= true then
				table.insert(names, p.Name)
			end
		end
		table.sort(names)
		folder:SetAttribute(ClothesConfig.PiecesAttribute, table.concat(names, ","))
	end
	tell()
	folder.ChildAdded:Connect(tell)
	folder.ChildRemoved:Connect(tell)
	-- (one of the game's own lifters comes to a screen whole, never limb by limb)
	if character.ModelStreamingMode == Enum.ModelStreamingMode.Default and Players:GetPlayerFromCharacter(character) == nil then
		character.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
	CollectionService:AddTag(folder, ClothesConfig.OutfitTag)
	folder.Parent = character
	-- (a moment later: the word "dressed" reached the screens before the clothes did, and the body was seen bare for a frame or
	--  two, Studio 2026-12-30)
	task.delay(0.6, function()
		if folder.Parent == character then
			character:SetAttribute(ClothesConfig.BareAttribute, nil)
		end
	end)
	-- (what everybody far away sees of them: one light mesh)
	if t then
		FarBody.dressed(character, t.rest, t.body.Name, folder)
	end
	return true
end

return MuscleWear
