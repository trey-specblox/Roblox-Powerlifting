--!strict
--[[
	WornGearConfig
	Shared / Config

	Wearing the Shop's gear (GAME_DESIGN.md 30.6, the money system's step 5;
	user 2026-10-30): one item per slot, worn as 3D models on R15 bodies,
	always visible, put on and taken off anywhere from MY GEAR. Looks only.

	The worn models are one uploaded asset (art/blender/WornGear_01.blend,
	built by art/scripts/build_worn_gear_01.py) whose pieces are named
	"Worn<Item>_<ShopConfig colour key>[_<Segment>]". The server welds each
	piece to one body part and scales it with that part's size; limb pieces
	are modelled on the right limb and worn on both.
]]

local WornGearConfig = {}

-- The group Model asset with every worn piece (art/exports/WornGear_01.glb, materials.json "WornGear_01"; 0 would
-- mean not uploaded: the gear is then saved and chosen, but not drawn).
WornGearConfig.AssetId = 130216457283907
-- The gear fitted to the cartoon bodies (version 9, uploaded 2026-11-16: the singlet's neckline a rounded U, the strap /
-- armhole notch fixed, every piece centred on its body, materials.json "CartoonGear09_<Build>". Version 8, 2026-11-16: version 7 rebuilt on the longer legs, knee 1.00,
-- the shorts ending above the knee sleeves, materials.json "CartoonGear08_<Build>", export_cartoon_08.py. Version 7, 2026-11-15: the singlet redesigned from the user's reference
-- and the knee sleeves rebuilt on the skin, art/scripts/build_cartoon_gear_07.py; the approved rigid lever belt at the
-- navel; suits, bench shirt, knee wraps and tilted wrist wraps as v5, build_cartoon_gear_05.py; put together by
-- export_cartoon_07.py, materials.json "CartoonGear07_<Build>"), one model per build, skinned pieces named
-- "<Worn>_<ColourKey>__<Part>", worn
-- like the clothes (WornGearFit.dressCartoon). 0 = not uploaded yet: a cartoon body then wears nothing rather than the
-- block-body pieces (they float off it).
-- v16 (2026-11-29, materials.json "CartoonGear16_<Build>", art/scripts/export_cartoon_15.py GEAR_EXPORT_NUM 16): the live
-- v12 gear with the squat suit, deadlift suit, bench shirt and knee wraps redesigned (art/scripts/build_cartoon_gear_08.py);
-- v16 = v15 with the suits' clean tonal seams and bigger chest emblem. v17 (2026-11-30, "CartoonGear17_<Build>", user:
-- "The shirt has these tears and gaps"): the colour seams of the bench shirt, suits and knee wraps closed (thinned whole,
-- not piece by piece), the bench shirt's chest label moving with the shirt under it, a little room at the armpit.
-- Was v16: Skinny 88238865937711, SkinnyFat 79325557975663, Fat 85816882811208, Fit 134682238602063, Muscular
-- 100494177938896, BigBuff 82019520988241; v15: Skinny 114702136939106, SkinnyFat
-- 105333149138613, Fat 98924427514029, Fit 109111634582566, Muscular 76776606792083, BigBuff 78391441548691; v12: Skinny
-- 87069610385590, SkinnyFat 84693693860715, Fat 120232504119452, Fit 106726945139710, Muscular 73580207323727, BigBuff
-- 78011781067261.
WornGearConfig.CartoonAssetIds = {
	Skinny = 80301809523990, SkinnyFat = 138685731946694, Fat = 91011203868001, Fit = 85832472730504,
	Muscular = 72760774804255, BigBuff = 72136260536359,
} :: { [string]: number }

-- The CENTRAL logo on the cartoon gear (art/logos/CentralGearLogo_03_White.png: white letters on clear, materials.json
-- "CentralGearLogo_03"). Each logo piece is a thin patch on the garment; the logo goes on it as a Decal tinted with the
-- item's colour for that key (a MeshPart's own texture can't take a colour). 0 = not uploaded: the logo pieces and the
-- label boxes behind them are left off (never an empty box, memory "gear-brand-central").
WornGearConfig.LogoImageId = 114644943724696
WornGearConfig.LogoKeys = { Patch = true, Text = true } :: { [string]: boolean }
WornGearConfig.LabelKeys = { Label = true } :: { [string]: boolean }
-- Which side of its patch each worn model's logo faces (wrist wraps: the outer side of each wrist). The bench shirt's
-- logo is across the chest since gear v15 (art/scripts/build_cartoon_gear_08.py, 2026-11-29; was on the back).
WornGearConfig.LogoFaces = {
	WornSinglet = Enum.NormalId.Front, WornSquatSuit = Enum.NormalId.Front, WornDeadliftSuit = Enum.NormalId.Front,
	WornBenchShirt = Enum.NormalId.Front, WornLeverBelt = Enum.NormalId.Back, WornKneeSleeve = Enum.NormalId.Front,
} :: { [string]: Enum.NormalId }

--[[
	Logo pieces that are TWO patches joined in one mesh: the singlet and the suits have a small logo on the chest (the top
	of the piece's box) and a wider one on the back (the bottom of the box) (art/scripts/build_cartoon_gear_07.py,
	front_patch: 0.46 x 0.12 front, 0.62 x 0.15 back). A Decal stretches the logo over the whole box, so the word landed
	in the empty middle and showed on neither patch (Studio 2026-11-18). These get one Texture per band instead, sized to
	the band (in studs, the same on every build) and moved onto it. `top` = the band's top is the box's top; otherwise its
	bottom is the box's bottom. Measured in Studio on all six builds.
]]
export type LogoBand = { face: Enum.NormalId, width: number, height: number, top: boolean }
local CHEST_AND_BACK: { LogoBand } = {
	{ face = Enum.NormalId.Front, width = 0.46, height = 0.12, top = true },
	{ face = Enum.NormalId.Back, width = 0.62, height = 0.15, top = false },
}
-- The suits' chest emblem is bigger (gear v15, art/scripts/build_cartoon_gear_08.py SUIT_LOGO_W/H: one clear emblem on
-- the chest as the reference suits, user 2026-11-29).
local SUIT_CHEST_AND_BACK: { LogoBand } = {
	{ face = Enum.NormalId.Front, width = 0.62, height = 0.16, top = true },
	{ face = Enum.NormalId.Back, width = 0.62, height = 0.15, top = false },
}
WornGearConfig.LogoBands = {
	WornSinglet = CHEST_AND_BACK, WornSquatSuit = SUIT_CHEST_AND_BACK, WornDeadliftSuit = SUIT_CHEST_AND_BACK,
} :: { [string]: { LogoBand } }

function WornGearConfig.logoFace(worn: string, partName: string): Enum.NormalId
	if worn == "WornWristWrap" then
		return if string.find(partName, "^Left") then Enum.NormalId.Left else Enum.NormalId.Right
	end
	return WornGearConfig.LogoFaces[worn] or Enum.NormalId.Front
end

--[[
	Worn models drawn from both sides (MeshPart.DoubleSided). Roblox draws a face from its front only; where the bench
	poses fold the bench shirt over itself (the front of the armpit with the arms up holding the bar: the body's own crease
	there, made deeper by the stiff shirt), the folded bit faces the body and vanished, and the skin showed through like a
	tear (user's Studio screenshots 2026-11-30, "I still see tears"). Drawn from both sides, the fold shows as shirt.
	Costs those pieces' triangles a second time, for lifters wearing that item only.
]]
WornGearConfig.DoubleSidedWorn = { WornBenchShirt = true } :: { [string]: boolean }

-- Holds the arms forward while a bench shirt is worn (art/scripts/shirt_animations.py; Movement priority, so every lift,
-- chalk, station and cardio animation, all Action, takes over by itself).
WornGearConfig.BenchShirtArmsAnimation = "rbxassetid://92842342723709"

-- The rough canvas (art/scripts/make_suit_canvas.py, a MaterialVariant in default.project.json) and the pieces of a `rough`
-- item that wear it. Its base material is Fabric.
WornGearConfig.RoughVariant = "Suit_RoughCanvas"
WornGearConfig.RoughKeys = { Body = true, Panel = true, Shoulder = true, Trim = true } :: { [string]: boolean }

-- Folder in the character that holds the worn pieces (rebuilt whenever what is worn changes).
WornGearConfig.FolderName = "WornGear"

export type Slot = {
	id: string,
	-- The ShopConfig category whose items go in this slot.
	category: string,
	label: string,
	-- The worn model's pieces start with this name.
	worn: string,
	-- Which R15 part each piece segment sits on ("" = pieces with no segment), and the joint it is placed from
	-- (WornGearConfig.Joints). A limb part (no Left/Right) is worn on both sides.
	parts: { [string]: { part: string, joint: string } },
}

-- In MY GEAR's order.
WornGearConfig.Slots = {
	{ id = "Singlet", category = "SINGLETS", label = "SINGLET", worn = "WornSinglet", parts = {
		Upper = { part = "UpperTorso", joint = "Neck" },
		Lower = { part = "LowerTorso", joint = "Waist" },
		Leg = { part = "UpperLeg", joint = "Hip" },
	} },
	-- Worn under the singlet (user 2026-11-06), so it has its own slot and takes nothing off.
	{ id = "BenchShirt", category = "BENCH SHIRTS", label = "BENCH SHIRT", worn = "WornBenchShirt", parts = {
		Upper = { part = "UpperTorso", joint = "Neck" },
		Lower = { part = "LowerTorso", joint = "Waist" },
		Sleeve = { part = "UpperArm", joint = "Shoulder" },
	} },
	{ id = "Belt", category = "BELTS", label = "BELT", worn = "WornLeverBelt",
		parts = { [""] = { part = "LowerTorso", joint = "Waist" } } },
	{ id = "KneeSleeves", category = "KNEE SLEEVES", label = "KNEE SLEEVES", worn = "WornKneeSleeve", parts = {
		Upper = { part = "UpperLeg", joint = "Knee" },
		Lower = { part = "LowerLeg", joint = "Knee" },
	} },
	{ id = "WristWraps", category = "WRIST WRAPS", label = "WRIST WRAPS", worn = "WornWristWrap",
		parts = { [""] = { part = "LowerArm", joint = "Wrist" } } },
	-- (2026-12-24) One worn accessory (a mask, a token: WornPropConfig), with one small boost of its own (ShopConfig
	-- `boost`), and one outfit (a long coat and what is carried with it): looks only, out of sight while its wearer
	-- lifts and at meets. Made on the live muscle body only, so there is no worn model here.
	{ id = "Accessory", category = "ACCESSORIES", label = "ACCESSORY", worn = "WornNoModel", parts = {} },
	{ id = "Outfit", category = "OUTFITS", label = "OUTFIT", worn = "WornNoModel", parts = {} },
} :: { Slot }

--[[
	Worn models that aren't a slot's own: an item says which with `worn`. They sit on the body as their slot's model does.
]]
local function partsOf(slotId: string): { [string]: { part: string, joint: string } }
	for _, slot in ipairs(WornGearConfig.Slots) do
		if slot.id == slotId then
			return slot.parts
		end
	end
	error("[WornGearConfig] no slot " .. slotId)
end
WornGearConfig.OtherModels = {
	{ worn = "WornSquatSuit", parts = partsOf("Singlet") },
	{ worn = "WornDeadliftSuit", parts = partsOf("Singlet") },
	{ worn = "WornKneeWrap", parts = partsOf("KneeSleeves") },
}

--[[
	A singlet or suit over a bench shirt is fitted wider on the torso, so the shirt's thick pleats stay under it (user: "wear
	you singlet over ur bench shirt"). Each part's size is multiplied by this, per part axis.
]]
WornGearConfig.OverShirt = {
	UpperTorso = Vector3.new(1.06, 1, 1.14),
	LowerTorso = Vector3.new(1.06, 1, 1.14),
} :: { [string]: Vector3 }

-- R15 parts that come in a Left and a Right.
WornGearConfig.LimbParts = { UpperArm = true, LowerArm = true, Hand = true, UpperLeg = true, LowerLeg = true, Foot = true }

--[[
	The default R15 body the models were fitted to (measured in Studio,
	2026-10-30): each part's size and centre relative to the HumanoidRootPart,
	right-hand side for limbs. A piece is scaled by the wearer's part size /
	this size (and placed from the part's centre if a joint mark is missing).
]]
WornGearConfig.DefaultBody = {
	UpperTorso = { size = Vector3.new(1.943, 1.698, 1.004), centre = Vector3.new(0, 0.249, 0) },
	LowerTorso = { size = Vector3.new(1.991, 0.401, 1.004), centre = Vector3.new(0, -0.800, 0) },
	UpperArm = { size = Vector3.new(1.001, 1.242, 1.002), centre = Vector3.new(1.472, 0.428, 0) },
	LowerArm = { size = Vector3.new(1.001, 1.118, 1.002), centre = Vector3.new(1.472, -0.202, 0) },
	UpperLeg = { size = Vector3.new(0.993, 1.363, 0.973), centre = Vector3.new(0.500, -1.471, 0) },
	LowerLeg = { size = Vector3.new(0.993, 1.301, 0.973), centre = Vector3.new(0.500, -2.334, 0) },
}

--[[
	The joints pieces are placed from, on the default body (relative to the
	HumanoidRootPart, right side for limbs). Every R15 avatar marks them with
	rig attachments ("<Side><Joint>RigAttachment" in the body part, e.g.
	RightKneeRigAttachment in RightUpperLeg and in RightLowerLeg; the torso's
	have no side), so a piece sits at the wearer's real joint whatever the
	shape of their body: a knee sleeve's two halves always meet at the knee.
	Measured in Studio, 2026-10-30.
]]
WornGearConfig.Joints = {
	Neck = Vector3.new(0, 1.098, 0),
	Waist = Vector3.new(0, -0.600, 0),
	Hip = Vector3.new(0.500, -1.000, 0),
	Knee = Vector3.new(0.500, -1.921, 0),
	Wrist = Vector3.new(1.472, -0.734, 0),
	Shoulder = Vector3.new(0.972, 0.847, 0),
}

--[[
	Three pieces whose centres the build script printed (relative to the
	HumanoidRootPart, Roblox axes), used to find how the uploaded model lies
	once loaded: the belt's middle, its buckle (to the front, -Z) and the
	singlet's trim (up, +Y).
]]
WornGearConfig.Anchors = {
	centre = { piece = "WornLeverBelt_Outer", at = Vector3.new(0, -0.800, 0) },
	front = { piece = "WornLeverBelt_Lever", at = Vector3.new(0.015, -0.800, -0.722) },
	up = { piece = "WornSinglet_Trim_Upper", at = Vector3.new(0, 0.684, 0) },
}

-- Materials by colour key; any other key is Fabric.
WornGearConfig.Materials = {
	Lever = Enum.Material.Metal,
	Text = Enum.Material.SmoothPlastic,
	Patch = Enum.Material.SmoothPlastic,
} :: { [string]: Enum.Material }
-- A colour key the item does not list keeps this.
WornGearConfig.FallbackColour = Color3.fromRGB(24, 24, 26)

-- The GEAR tab's key.
WornGearConfig.OpenKey = Enum.KeyCode.Y

function WornGearConfig.slot(id: string): Slot?
	for _, slot in ipairs(WornGearConfig.Slots) do
		if slot.id == id then
			return slot
		end
	end
	return nil
end

-- Whether a ShopConfig item goes in this slot.
function WornGearConfig.fits(slot: Slot, item: { category: string, slot: string? }): boolean
	if item.slot then
		return item.slot == slot.id
	end
	return item.category == slot.category
end

-- The slot a ShopConfig category goes in, or nil.
function WornGearConfig.slotForCategory(category: string): Slot?
	for _, slot in ipairs(WornGearConfig.Slots) do
		if slot.category == category then
			return slot
		end
	end
	return nil
end

return WornGearConfig
