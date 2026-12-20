--!strict
--[[
	MuscleWear: puts the muscle body's clothes on a character (GAME_DESIGN §38.8: shorts are always on; a singlet
	replaces them; the lever belt goes over either).

	A muscle body has no fixed builds, so nothing here is an uploaded model. For each body the game FITS the garment
	(MuscleGearFit, a copy of the Blender tools) and BUILDS it as one bendable piece (MuscleGear). Both are slow enough
	to matter (a fit is a few hundred milliseconds of server time), so this module keeps:
	  * the FITS, one per body and cut: a body is its weight class and rounded lift levels, the same key MuscleBody
	    keeps its pieces under, so every lifter with that body shares the fit;
	  * the BUILT pieces, one per fit and set of colours, copied onto each wearer.
	Both are forgotten oldest-first past a fixed number, so memory stays bounded however many bodies pass through.

	It decides nothing about who wears what: the caller says the cut and the colours (LifterBodyService.dressOutfit).
	The clothes go in the character's ClothesConfig.FolderName folder, replacing whatever was there, at the moment the
	new ones are ready (never a bare moment in between). The hips' body piece takes the garment's main colour: all of
	it lies under the shorts or singlet, and it is what shows if a bent hip ever opens the cloth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local CoachBodyConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachBodyConfig"))

local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))
local MuscleGearFit = require(script.Parent:WaitForChild("MuscleGearFit"))
local MuscleGearLimbs = require(script.Parent:WaitForChild("MuscleGearLimbs"))

local MuscleWear = {}

export type Want = {
	cut: string, -- "shorts" or "singlet"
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
}

local MAX_FITS = 60 -- fitted garments kept (each a few thousand numbers)
local MAX_BUILT = 40 -- built pieces kept, ready to copy
local BELT_CLEAR_BARE, BELT_CLEAR_CLOTH = 0.02, 0.045 -- the belt's inner face off the body (MuscleGearFit.belt)
local SERIAL = "MuscleWearSerial" -- on the character: the latest request wins
local SKIN = "MuscleWearSkin" -- on the hips' piece: its own skin colour, kept in case it is ever needed back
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
	return store
end

type Built = { part: MeshPart, centre: Vector3 }
local fits = newStore(MAX_FITS, nil :: ((any) -> ())?)
local built = newStore(MAX_BUILT, function(entry: Built)
	entry.part:Destroy()
end)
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
function MuscleWear.clear(character: Model)
	character:SetAttribute(SERIAL, ((character:GetAttribute(SERIAL) :: number?) or 0) + 1)
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old:Destroy()
	end
end

function MuscleWear.dress(character: Model, want: Want): boolean
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local classKg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	if typeof(levels) ~= "Vector3" or typeof(classKg) ~= "number" then
		return false
	end
	local serial = ((character:GetAttribute(SERIAL) :: number?) or 0) + 1
	character:SetAttribute(SERIAL, serial)
	-- (at once, before any fitting: the hips are never skin while the cloth is being made)
	local hips = character:FindFirstChild("LowerTorso")
	if hips and hips:IsA("BasePart") then
		if hips:GetAttribute(SKIN) == nil then
			hips:SetAttribute(SKIN, hips.Color)
		end
		hips.Color = want.main
	end
	-- (a coach on his own muscle body is fitted on that body: CoachBodyConfig)
	local coach = character:GetAttribute(CoachBodyConfig.Attribute)
	local t = if typeof(coach) == "string" then MuscleBody.coachTemplates(coach)
		else MuscleBody.templatesFor(levels.X, levels.Y, levels.Z, classKg)
	local jointAt = if t then jointPlaces(t) else nil
	if t == nil or jointAt == nil then
		return false
	end
	local body = t.body.Name
	local cut = if want.cut == "singlet" then "singlet" else "shorts"
	local fitted: MuscleGearFit.Fitted? = fitOnce(body .. "|" .. cut, function()
		-- (a coach: his torso's own width against the class body)
		local spec = if typeof(coach) == "string" then CoachBodyConfig.Bodies[coach] else nil
		local width = MuscleBody.classSize(classKg).X
			* (if spec then spec.torsoWidth * spec.scale / (classKg / 59) ^ 0.14 else 1)
		return MuscleGearFit.singlet(t.body, t.rest, jointAt, width, cut, if spec then spec.legEase else nil)
	end)
	local beltClear = if cut == "singlet" then BELT_CLEAR_CLOTH else BELT_CLEAR_BARE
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
	if fitted == nil or character.Parent == nil or character:GetAttribute(SERIAL) ~= serial then
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = ClothesConfig.FolderName
	-- (an all-over print, the TTT singlet 2026-12-19: the cloth itself carries the picture; its printed colours are built
	--  white so the picture shows true, the trims keep theirs)
	local wrap = if want.print and want.print.mode == "wrap" and cut == "singlet" and t.rest.UpperTorso then want.print else nil
	local cloth, centre = copyOf(string.format("%s|%s|%s%s%s|%s", body, cut, hex(want.main), hex(want.panel), hex(want.piping),
		if wrap then wrap.image else ""), function()
		if wrap then
			local part, at = MuscleGear.build(fitted.singlet, { Main = Color3.new(1, 1, 1), Panel = Color3.new(1, 1, 1),
				Piping = want.piping }, fitted.joints, MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers),
				MuscleGear.wrapUV(fitted.singlet, t.rest.UpperTorso, { Main = true, Panel = true }, wrap))
			if part then
				part.TextureContent = Content.fromUri(wrap.image)
			end
			return part, at
		end
		return MuscleGear.build(fitted.singlet, { Main = want.main, Panel = want.panel, Piping = want.piping }, fitted.joints,
			MuscleGear.bindPlaces(fitted.joints, t.rest, fitted.helpers))
	end)
	if cloth == nil or character.Parent == nil or character:GetAttribute(SERIAL) ~= serial then
		if cloth then
			cloth:Destroy()
		end
		return false
	end
	cloth.Name = if cut == "singlet" then "MuscleSinglet" else "MuscleShorts"
	if not MuscleGear.attach(character, cloth, centre, t.rest, "LowerTorso", fitted.joints, fitted.helpers) then
		cloth:Destroy()
		return false
	end
	cloth.Parent = folder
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
			if MuscleGear.attach(character, printed, printCentre, t.rest, "LowerTorso", fitted.joints, fitted.helpers) then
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
		local part, beltCentre = copyOf(string.format("%s|belt%.3f|%s%s%s%s", body, beltClear, hex(palette.Outer),
			hex(palette.Lining), hex(palette.Stitch), hex(palette.Lever)), function()
			return MuscleGear.build(fittedBelt, palette)
		end)
		if part then
			part.Name = "MuscleBelt"
			if MuscleGear.attach(character, part, beltCentre, t.rest, fittedBelt.on) then
				part.Parent = folder
			else
				part:Destroy()
			end
		end
	end
	-- The limb gear (MuscleGearLimbs): one fit per body, side and kind, one built piece per fit and colours.
	local function limb(name: string, fitKey: string, make: () -> any, palette: { [string]: Color3 }, anchor: string)
		local cloth = fitOnce(body .. "|" .. fitKey, make)
		if cloth == nil or character.Parent == nil or character:GetAttribute(SERIAL) ~= serial then
			return
		end
		local names = {}
		for key, colour in pairs(palette) do
			table.insert(names, key .. hex(colour))
		end
		table.sort(names)
		local part, limbCentre = copyOf(body .. "|" .. fitKey .. "|" .. table.concat(names), function()
			return MuscleGear.build(cloth.piece, palette, cloth.joints, MuscleGear.bindPlaces(cloth.joints, t.rest, cloth.helpers))
		end)
		if part then
			part.Name = name
			if MuscleGear.attach(character, part, limbCentre, t.rest, anchor, cloth.joints, cloth.helpers) then
				part.Parent = folder
			else
				part:Destroy()
			end
		end
	end
	local knees = want.knees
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
			end, palette, side .. "UpperLeg")
		end
	end
	local wrists = want.wrists
	if wrists then
		local body0 = wrists.Body or Color3.fromRGB(22, 22, 24)
		local palette = { Body = body0, Stripes = wrists.Stripes or body0, Tail = wrists.Tail or body0 }
		for _, side in ipairs({ "Left", "Right" }) do
			limb(side .. "WristWrap", "wrist" .. side, function()
				return MuscleGearLimbs.wrist(t.body, t.rest, t.joints :: any, side)
			end, palette, side .. "LowerArm")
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
		if fittedShirt and character.Parent and character:GetAttribute(SERIAL) == serial then
			local fs = fittedShirt
			local part, shirtCentre = copyOf(string.format("%s|benchshirt|%s", body, hex(main)), function()
				return MuscleGear.build(fs.singlet, { Body = main, Trim = trim }, fs.joints,
					MuscleGear.bindPlaces(fs.joints, t.rest, fs.helpers))
			end)
			if part then
				part.Name = "MuscleBenchShirt"
				if MuscleGear.attach(character, part, shirtCentre, t.rest, "LowerTorso", fs.joints, fs.helpers) then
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
	if character.Parent == nil or character:GetAttribute(SERIAL) ~= serial then
		folder:Destroy()
		return false
	end
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old:Destroy()
	end
	folder.Parent = character
	return true
end

return MuscleWear
