--!strict
--[[
	MeshTwins
	Server / World

	Many uploaded pieces have the SAME SHAPE as another piece, uploaded again under another asset id: the left and right
	rods of a rack, six Hall of Fame portrait frames, the Nationals building's two end walls (exact copies), and, at
	other sizes, 55 plain boxes (glowing strips, screens, glass panes, labels), the CENTRAL lettering on many props, the
	machines' pins and shrouds (the same shape stretched). Every different id is one more mesh a phone has to load and
	draw separately.

	apply() swaps each such piece for a copy of ONE piece of its group, set to the piece's own place, SIZE, name, colour,
	material, attributes and tags, with its children (SurfaceGuis, SurfaceAppearance, lights ...) moved over. A MeshPart
	stretches its mesh to its Size, so the copy fills exactly the same shape. The world looks the same; it uses one mesh
	where it used two to fifty-five.

	Checked in Studio on 2026-12-20 (AssetService:CreateEditableMeshAsync), every lobby mesh against every other:
	  * twins(): every face, its corner positions, its winding (which way it faces) and its UVs match;
	  * group(): the same after each mesh is scaled to a 1 x 1 x 1 box (positions to 0.001 of the box, winding, UVs).
	    Only pieces in plain materials (SmoothPlastic, Neon, Glass) with no texture are in group(): a stretched copy of a
	    patterned material (wood, metal, fabric ...) could tile differently, so those 17 were left out.
	Pieces that only LOOK alike (mirrored left/right pieces) are not listed: their faces point the other way.
	Lobby audit (PerformanceAudit, client in the lobby): 982 -> 953 from twins() alone.
]]

local MeshTwins = {}

local function id(n: number): string
	return "rbxassetid://" .. tostring(n)
end

-- Groups of meshes with the same shape; every group shares one mesh. Groups that share an id are joined.
local parentOf: { [string]: string } = {}
local function find(x: string): string
	local p = parentOf[x]
	if p == nil then
		parentOf[x] = x
		return x
	end
	if p == x then
		return x
	end
	local root = find(p)
	parentOf[x] = root
	return root
end
local function group(...: number)
	local first = find(id((...)))
	for _, other in ipairs({ ... }) do
		local root = find(id(other))
		if root ~= first then
			parentOf[root] = first
		end
	end
end
local twins = group -- (exact copies: the same thing, kept apart below for the record)

twins(110102917977810, 111043553321642) -- MegaphoneTable_Top, CoolerStation_Top (beach)
twins(123151888801450, 87996362321908) -- ComboRack_01 Upright_Left, Upright_Right
twins(76258277533568, 134867248838822) -- SignTrading_Glow, SignHallOfFame_Glow
twins(123927452607113, 89223792036424) -- ComboRack_02 Rod_Left, Rod_Right
twins(81042219778206, 133551913375845) -- TricepPulldown_Top, LatPulldown_Top
twins(98110427079606, 128139568525261) -- NatEndLeft_Wood, NatEndRight_Wood
twins(130915269113118, 75000127721376) -- NatEndLeft_Wall, NatEndRight_Wall
twins(97378018868308, 119163286106420, 72796857139015, 76140390147145, 123578241082226, 117115676252424) -- HallOfFame_Portrait 1/2/6/8/11/12
twins(112938379294081, 88759213934443) -- SafetyArm_Left, SafetyArm_Right
twins(139904347710551, 75334683671880) -- NatBay_Lamp, NatBayEnd_Lamp
twins(139325594623617, 133221347638974) -- NatBay_Column, NatBayEnd_Column
twins(99333389435327, 94800515784139) -- ComboRack_02 HookPost_Left, HookPost_Right
twins(138712651135634, 132742139189539) -- NatBay_LampArm, NatBayEnd_LampArm
twins(96747560685934, 95118045602499) -- SignTrading_Board, SignHallOfFame_Board
twins(133851299055361, 115623256588199) -- CoolerStation_CoolerA, CoolerB
twins(113641422108899, 126340724504057) -- DumbbellRack_Text, FarmerHandle_Text
twins(127248146654850, 96068307955423) -- MerchWall_ShakerB, ShakerC
twins(123383015450277, 109289919200184, 86858795712979, 84704020120768, 120058960058119, 138029093373283) -- HallOfFame_Plaque 2/3/6/7/8/12
twins(118514874324941, 140012119816566) -- CommCentre_InlayEast, InlayWest
twins(112107205699640, 124190466991916) -- NatEndLeft_Windows, NatEndRight_Windows

-- The same shape at other sizes (plain materials only, see the top).
group(82559889632727, 136410310819582, 94892413939680, 122913260165942, 76258277533568, 73301780849944, 91068990230323,
	97378018868308, 118514874324941, 111893089454989, 133939626154642, 72721177128705, 91365471748662, 130777961505846,
	93064886711227, 119923512148894, 122857849180826, 95907636992487, 92489538133231, 120238457623161, 104107167478346,
	117043460968451, 125680253549230, 80197091291424, 117788571849774, 72728412973106, 94106041293075, 98381722932674,
	88238691102701, 82796488104834, 74682904634057, 129055246037600, 89759983577383, 138544745666717, 85557239741253,
	119843819093828, 107891199789307, 75877828963376, 111839575997428, 96831300219555, 119619359835433, 81780829748479,
	82262640685726, 134880747230976, 114653958648257, 111002059766657, 134764146642072, 112914539838959, 83831444699129,
	138712651135634, 139904347710551, 100176434431157, 100404325985369, 130915269113118, 99656000948120)
-- (^ plain boxes: MediaWall/HangCube/InfoTotem/TradeBoard/ClassBoard/Workstation/MeetDesk monitor screens, glows and
--  light strips, glass panes, labels, plinths, NamePlaque_Face, Treadmill_Belt, SkiErg_Grip, StrongmanArch banner ...)
group(113641422108899, 129957156823386, 115740942260136, 70785904674183, 75531425400996, 131681487560794) -- FarmerHandle/MassageGun/WristWrapHanging/SoapDispenser _Text, CardioTV/SkiErg _Logo
group(135271417106638, 93004984142379, 95297923350782, 75638206271991, 102021803778475, 88087187834575) -- Medal/LeverBelt/GymBag/Espresso _Text, MerchWall_Lettering, CardioTV_SoundbarLogo
group(119761013484037, 116030916442412, 110860049330054, 99483988252504, 115759359694478) -- StrongLog/HexDumbbell/Headphones _Text, LatPulldown/SeatedRow _Logo
group(131723880535970, 80262959611531, 99505462558638, 85665363442928) -- the four machines' _Shroud
group(119039766468645, 81174704218125, 108817113479234, 134926623409698) -- the four machines' _Pin
group(100842732911192, 73643145434429, 96314054212742) -- StrongLog_Body, ExerciseBike_Shroud, Rower_Shroud
group(129300011141050, 109714366310579, 110525533765502) -- TradeBooth_Pad, Podium_Base, HerculesBase_Mat
group(74107772131266, 96514253097100, 88904001555265) -- Yoke_Pad, YogaMat_Body, MassageTable_Bolster
group(115766883054473, 135344656283721) -- TricepPulldown_Plate, LatPulldown_Plate
group(83980645183925, 115137541065022) -- TricepPulldown_Text, LatPulldown_Text
group(122703467075176, 137371917181076) -- RoundMirror_Glow, RoundMirror_Glass
group(112849379675933, 92860040195090) -- GymEntry_FinGlow, WChewsFront_Door
group(81042219778206, 139747465910639) -- TricepPulldown_Top, SeatedRow_Top
group(133159810338152, 78647727951264) -- NatBay_Inside, NatPorch_Gable
group(86395454979896, 135419073534185) -- PendantLamp_Bulb, Muffin_Top

-- A copy of `source` (its mesh) standing in for `twin` (everything else).
local function standIn(source: MeshPart, twin: MeshPart): MeshPart
	local copy = source:Clone()
	copy:ClearAllChildren()
	for name in pairs(copy:GetAttributes()) do
		copy:SetAttribute(name, nil)
	end
	for _, tag in ipairs(copy:GetTags()) do
		copy:RemoveTag(tag)
	end
	copy.Name = twin.Name
	copy.Size = twin.Size
	copy.CFrame = twin.CFrame
	copy.Anchored = twin.Anchored
	copy.Color = twin.Color
	copy.Material = twin.Material
	copy.MaterialVariant = twin.MaterialVariant
	copy.Reflectance = twin.Reflectance
	copy.Transparency = twin.Transparency
	if copy.TextureID ~= twin.TextureID then
		copy.TextureID = twin.TextureID
	end
	copy.CastShadow = twin.CastShadow
	copy.CanCollide = twin.CanCollide
	copy.CanQuery = twin.CanQuery
	copy.CanTouch = twin.CanTouch
	copy.Massless = twin.Massless
	copy.CollisionGroup = twin.CollisionGroup
	copy.Locked = twin.Locked
	for name, value in pairs(twin:GetAttributes()) do
		copy:SetAttribute(name, value)
	end
	for _, tag in ipairs(twin:GetTags()) do
		copy:AddTag(tag)
	end
	for _, child in ipairs(twin:GetChildren()) do
		child.Parent = copy
	end
	return copy
end

--[[
	Swaps every twin under `roots` (templates, before anything is cloned from them) for a stand-in made from its
	original's mesh, when that original is also under `roots`. Returns how many pieces were swapped.
]]
function MeshTwins.apply(roots: { Instance }): number
	-- each group's source: its first-listed mesh when that is here, else the first of its meshes found
	local sourceOf: { [string]: MeshPart } = {}
	local found: { MeshPart } = {}
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("MeshPart") and parentOf[d.MeshId] ~= nil then
				local key = find(d.MeshId)
				local current = sourceOf[key]
				if current == nil or (d.MeshId == key and current.MeshId ~= key) then
					sourceOf[key] = d
				end
				table.insert(found, d)
			end
		end
	end
	local swapped = 0
	for _, twin in ipairs(found) do
		local source = sourceOf[find(twin.MeshId)]
		if source and source.MeshId ~= twin.MeshId then
			local parent = twin.Parent
			local copy = standIn(source, twin)
			copy.Parent = parent
			if parent and parent:IsA("Model") and parent.PrimaryPart == twin then
				parent.PrimaryPart = copy
			end
			twin:Destroy()
			swapped += 1
		end
	end
	return swapped
end

return MeshTwins
