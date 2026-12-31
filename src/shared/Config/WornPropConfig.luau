--!strict
--[[
	WornPropConfig
	Shared / Config

	SOLID THINGS A LIFTER WEARS OR CARRIES (a mask, a token on the belt, a lantern, an oar on the back): models made in
	Blender and uploaded, put on by the server (Economy/WornProps) on any muscle body. A ShopConfig item names them in
	`props`; a computer lifter's or a gym person's MuscleWear.Want can too.

	Each prop:
		asset     the uploaded model it is in; its pieces are named "<Prop>_<Piece>"
		foot      where its own zero is in that model (studs), and `up` = that point is its bottom ("Foot") or it
		          hangs from its top ("Ring")
		place     where it goes:
		            "HipLeft" / "HipRight"  hangs at the belt, in front of the hip, off the cloth
		            "Back"                  slung across the back, clear of the coat
		            "Ears"                  one on each side of the head with a band over the hair
		            "Hair" / "Face"         on the head itself: hair, a mask over the face
		            "Brow"                  a band tied round the head, over the hair
		            "HeadTop"               a hat, over the hair
		            "Tail"                  grows from the small of the back (client World/TailSway swings it)
		            "HeadSide"              on the side of the head, over the hair, looking up and out
		scale     its size on a 93 kg lifter (it grows and shrinks a little with the body)
		materials piece -> material; `glow` = the piece that shines, with a small light
		tuck      out of sight while its wearer lifts, sits or rides (client World/OutfitTuck), as the coat is
]]

export type Prop = {
	asset: number,
	at: Vector3,
	place: string,
	scale: number,
	materials: { [string]: Enum.Material },
	glow: { piece: string, colour: Color3, range: number, brightness: number }?,
	clear: { [string]: number }?, -- piece -> its transparency
	tuck: boolean,
	ring: number?, -- ("Face") it goes all the way round the head: how far out its own inside is, in studs
	turned: boolean?, -- (its model file arrived turned half round: a .glb from Blender 5.4)
	tint: Color3?, -- (its painted colours a shade warmer or darker)
	aura: boolean?, -- while it is worn, slim gold flames rise off the whole body (client World/GearGlow)
	upright: boolean?, -- ("Back") its own top goes over the shoulder, not its bottom
}

local WornPropConfig = {}

local REEDS = 70473421605533 -- art/blender/FerryReeds_01.blend, art/scripts/build_ferry_reeds_01.py
local FERRY = 107183240674066 -- art/blender/FerryProps_01.blend, art/scripts/build_ferry_props_01.py

local DRUM = 118723465132730 -- art/blender/DrumProps_01.blend, art/scripts/build_drum_props_01.py

local RYO = 77445946394566 -- art/blender/RyoProps_01.blend, art/scripts/build_ryo_props_01.py
local ECLIPSE = 103743068404682 -- art/blender/RyoProps_02.blend, art/scripts/build_ryo_props_02.py
local NIGHT = 75385636900159 -- art/blender/EclipseProps_01.blend, art/scripts/build_eclipse_props_01.py
local SENPU = 106369331092548 -- art/blender/SenpuProps_01.blend, art/scripts/build_senpu_props_01.py
local WUKONG = 107246286119506 -- art/blender/WukongProps_01.blend, art/scripts/build_wukong_props_01.py
local PEACHES = 92504241371512 -- art/blender/WukongProps_02.blend, art/scripts/build_wukong_props_02.py
local KING = 87294895355821 -- art/blender/WukongScene_01.blend, art/scripts/build_wukong_scene_01.py
local QUEENSCENE = 113876620621053 -- art/blender/QueenScene_01.blend, art/scripts/build_queen_scene_01.py
local QUEENSTONE = 79432640547271 -- art/blender/QueenStone_01.blend, art/scripts/build_queen_stone_01.py
local QUEENSTRAP = 99217519459962 -- art/blender/QueenStrap_01.blend, art/scripts/build_queen_strap_01.py
local QUEENPOWERS = 107796308180744 -- art/blender/QueenPowers_01.blend, art/scripts/build_queen_powers_01.py
local QUEEN = 127332947449331 -- art/blender/QueenHair_01.blend, art/scripts/build_queen_hair_01.py
local TRAINING = 94874543204973 -- art/blender/TrainingProps_01.blend, art/scripts/build_training_props_01.py
local BEDROOM = 129952942944182 -- art/blender/DreamBedroom_01.blend, art/scripts/build_dream_bedroom_01.py
local OFFICE = 80214398201395 -- art/blender/OwnerOffice_01.blend, art/scripts/build_owner_office_01.py
local SANTA = 132361568206698 -- art/blender/SantaHat_01.blend, art/scripts/build_santa_hat_01.py
local TITAN = 94715593499221 -- art/blender/TitanCan_01.blend, art/scripts/build_titan_can_01.py
local HIVE = 104762738718896 -- art/blender/HiveProps_01.blend, art/scripts/build_hive_props_01.py

local WOOD = Enum.Material.SmoothPlastic
local WET = Enum.Material.SmoothPlastic
local CLOTH = Enum.Material.Plastic

local OFFICE_LOOKS = { Wood = WOOD, Gold = Enum.Material.Metal, Plate = Enum.Material.Metal, Leather = CLOTH, Things = WOOD, Cloth = CLOTH }
local INKED = { Ink = Enum.Material.Neon, Rim = Enum.Material.Neon }

WornPropConfig.Props = {
	BoundOar = { asset = FERRY, at = Vector3.new(-3.0, 4.2, 0), place = "Back", scale = 0.92, tuck = true,
		materials = { Shaft = WOOD, GripRope = CLOTH, NeckRope = CLOTH, Cloth = CLOTH, Tail = CLOTH } },
	GlassOar = { asset = FERRY, at = Vector3.new(-1.2, 4.2, 0), place = "Back", scale = 0.92, tuck = true,
		materials = { Shaft = WOOD, GripRope = CLOTH, NeckRope = CLOTH, Blade = Enum.Material.Glass }, clear = { Blade = 0.18 },
		glow = { piece = "Blade", colour = Color3.fromRGB(150, 240, 215), range = 7, brightness = 0.6 } },
	OtterMask = { asset = FERRY, at = Vector3.new(0.9, 0.95, 0), place = "HeadSide", scale = 0.86, tuck = false,
		materials = { Shell = WOOD, Ears = WOOD, Nose = WOOD, Whiskers = WOOD } },
	Lantern = { asset = FERRY, at = Vector3.new(2.7, 1.5, 0), place = "HipLeft", scale = 0.62, tuck = true,
		materials = { Frame = Enum.Material.Metal, Handle = Enum.Material.Metal, Light = Enum.Material.Neon },
		glow = { piece = "Light", colour = Color3.fromRGB(255, 186, 84), range = 8, brightness = 0.9 } },
	FerryToken = { asset = FERRY, at = Vector3.new(4.2, 1.1, 0.02), place = "HipRight", scale = 0.52, tuck = false,
		materials = { Disc = Enum.Material.Metal, Marks = Enum.Material.Metal } },
	-- THE FULL VOLUME SET (Rorik Drumm)
	BigBeater = { asset = DRUM, at = Vector3.new(-4.0, 3.5, 0), place = "Back", scale = 0.80, tuck = true, upright = true,
		materials = { Shaft = WOOD, Grip = CLOTH, Head = Enum.Material.Fabric, Bands = Enum.Material.Metal } },
	DrumKey = { asset = DRUM, at = Vector3.new(-1.2, 1.0, 0), place = "HipRight", scale = 0.58, tuck = false,
		materials = { Brass = Enum.Material.Metal } },
	EarCup = { asset = DRUM, at = Vector3.new(0, 0.6, 0), place = "Ears", scale = 0.86, tuck = false,
		materials = { Shell = WOOD, Cushion = CLOTH, Brass = Enum.Material.Metal } },
	DrumStick = { asset = DRUM, at = Vector3.new(-2.4, 0.64, 0), place = "Scene", scale = 1, tuck = false, materials = { Wood = WOOD, Tape = CLOTH } },
	RopeDrum = { asset = DRUM, at = Vector3.new(3.0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Shell = WOOD, Skin = CLOTH, Hoops = Enum.Material.Metal, Cords = CLOTH, Ears = CLOTH } },
	Cymbal = { asset = DRUM, at = Vector3.new(6.6, 1.0, 0), place = "Scene", scale = 1, tuck = false, materials = { Brass = Enum.Material.Metal } },
	GreatDrum = { asset = DRUM, at = Vector3.new(13.0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Skin = CLOTH, Hoop = Enum.Material.Metal, Rim = WOOD } },
	SoundHoop = { asset = 84310446025536, at = Vector3.zero, place = "Scene", scale = 1, tuck = false, -- DrumProps_02.blend
		materials = { Brass = Enum.Material.Metal, Shell = Enum.Material.Plastic } },
	-- THE LAST ECLIPSE SET: Ryo Tachi (Ichigo)'s final form, what the player wears (the mane goes away for a lift)
	DarkHair = { asset = ECLIPSE, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH } },
	DarkMane = { asset = ECLIPSE, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = true, materials = { Hair = CLOTH } },
	FaceWrap = { asset = ECLIPSE, at = Vector3.new(4.0, 0, 0), place = "Face", scale = 1, tuck = false, ring = 0.627, materials = { Wrap = CLOTH, Lines = CLOTH } },
	-- (his moves' black ink: flat black with violet edges, whatever the light)
	InkOne = { asset = NIGHT, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	InkTwo = { asset = NIGHT, at = Vector3.new(8, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	InkShroud = { asset = NIGHT, at = Vector3.new(18, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	NightDome = { asset = NIGHT, at = Vector3.new(36, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	NightCut = { asset = NIGHT, at = Vector3.new(52, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	ShadowBlade = { asset = NIGHT, at = Vector3.new(58, 0, 0), place = "Scene", scale = 1, tuck = false, materials = INKED },
	-- Ryo Tachi himself, in the gym
	SpikyHair = { asset = RYO, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH } },
	HalfMask = { asset = RYO, at = Vector3.new(3.0, 0, 0), place = "Face", scale = 1, tuck = false, materials = { Shell = WOOD, Eye = WOOD, Iris = Enum.Material.Neon, Marks = WOOD } },
	GreatBlade = { asset = RYO, at = Vector3.new(6.0, 3.6, 0), place = "Back", scale = 0.88, tuck = true, upright = false,
		materials = { Blade = Enum.Material.Metal, Edge = Enum.Material.Metal, Cloth = CLOTH, Tail = CLOTH } },
	SlimBlade = { asset = RYO, at = Vector3.new(9.0, 0.82, 0), place = "Hand", scale = 1, tuck = true, materials = { Blade = Enum.Material.Metal, Edge = Enum.Material.Neon, Grip = CLOTH } },
	OathBadge = { asset = RYO, at = Vector3.new(11.5, 0, 0), place = "HipRight", scale = 0.62, tuck = false, materials = { Wood = WOOD, Mark = WOOD, Cord = CLOTH } },
	-- THE GOLD GALE SET (Haruki Senpu (Naruto))
	WhirlHair = { asset = SENPU, turned = true, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH, Tie = CLOTH } },
	GaleHair = { asset = SENPU, turned = true, at = Vector3.new(5, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH },
		glow = { piece = "Hair", colour = Color3.fromRGB(255, 206, 120), range = 6, brightness = 0.25 }, aura = true, tint = Color3.fromRGB(248, 178, 84) },
	WhirlBand = { asset = SENPU, turned = true, at = Vector3.new(10, 0, 0), place = "Brow", scale = 1, tuck = false,
		materials = { Band = CLOTH, Tails = CLOTH, Plate = Enum.Material.Metal, Mark = WOOD } },
	GaleBall = { asset = SENPU, turned = true, at = Vector3.new(16, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Heart = Enum.Material.Neon, Inner = Enum.Material.Neon, Outer = Enum.Material.Neon }, clear = { Inner = 0.35, Outer = 0.6 } },
	GaleDome = { asset = SENPU, turned = true, at = Vector3.new(20, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Lines = Enum.Material.Neon } },
	GaleCoil = { asset = SENPU, turned = true, at = Vector3.new(24, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Ribbon = Enum.Material.Neon } },
	FloorWhirl = { asset = SENPU, turned = true, at = Vector3.new(28, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Lines = Enum.Material.Neon } },
	-- BRUNHILD'S HAIR AND CROWN: the braid and the crown stay on during a lift, the long waves are put away (they would lie through the bar)
	QueenBraid = { asset = QUEEN, turned = true, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH } },
	QueenLocks = { asset = QUEEN, turned = true, at = Vector3.new(5, 0, 0), place = "Hair", scale = 1, tuck = true, materials = { Hair = CLOTH } },
	QueenCrown = { asset = QUEEN, turned = true, at = Vector3.new(10, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Gold = Enum.Material.Metal, Ruby = Enum.Material.Glass } },
	-- THE KING'S SET (Sun Wukong (Goku))
	MonkeyHair = { asset = WUKONG, turned = true, at = Vector3.new(0, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH } },
	MonkeyFire = { asset = WUKONG, turned = true, at = Vector3.new(5, 0, 0), place = "Hair", scale = 1, tuck = false, materials = { Hair = CLOTH },
		glow = { piece = "Hair", colour = Color3.fromRGB(255, 244, 222), range = 7, brightness = 0.35 }, aura = true },
	GoldCirclet = { asset = WUKONG, turned = true, at = Vector3.new(10, 0, 0), place = "Brow", scale = 1, tuck = false, materials = { Gold = Enum.Material.Metal } },
	MonkeyTail = { asset = WUKONG, turned = true, at = Vector3.new(15, 0, 0), place = "Tail", scale = 1, tuck = false, materials = { Fur = CLOTH }, tint = Color3.fromRGB(205, 200, 200) },
	KingStaff = { asset = WUKONG, turned = true, at = Vector3.new(20, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Iron = Enum.Material.Metal, Gold = Enum.Material.Metal } },
	KingCloud = { asset = WUKONG, turned = true, at = Vector3.new(27, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Cloud = CLOTH } },
	BowlTower = { asset = PEACHES, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Bowls = WOOD } },
	KingPeach = { asset = PEACHES, turned = true, at = Vector3.new(5, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Flesh = CLOTH, Leaf = CLOTH } },
	KingGiant = { asset = KING, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Body = Enum.Material.Neon, Head = Enum.Material.Neon, Eyes = Enum.Material.Neon, Mane = Enum.Material.Neon, UpperL = Enum.Material.Neon, UpperR = Enum.Material.Neon, ForeL = Enum.Material.Neon, ForeR = Enum.Material.Neon } },
	KingMountain = { asset = KING, turned = true, at = Vector3.new(24, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Rock = CLOTH, Cracks = Enum.Material.Neon } },
	MountainRocks = { asset = KING, turned = true, at = Vector3.new(42, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { All = CLOTH } },
	FloorSlabs = { asset = KING, turned = true, at = Vector3.new(58, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { All = CLOTH } },
	-- (Brunhild's scenes: her shield, the gate of fire, the flames that shut round her; two of them stand at minus their place in the .blend)
	QueenShield = { asset = QUEENSCENE, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Enamel = Enum.Material.SmoothPlastic, Gold = Enum.Material.Metal, Ivory = Enum.Material.SmoothPlastic, Wood = WOOD } },
	QueenGate = { asset = QUEENSCENE, turned = true, at = Vector3.new(-14, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Flames = Enum.Material.Neon, Hoop = Enum.Material.Neon, Veil = Enum.Material.Neon } },
	QueenFlames = { asset = QUEENSCENE, turned = true, at = Vector3.new(-28, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Outer = Enum.Material.Neon, Inner = Enum.Material.Neon } },
	QueenStone = { asset = QUEENSTONE, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Rock = Enum.Material.Rock, Quartz = Enum.Material.Glass } },
	QueenStrap = { asset = QUEENSTRAP, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Leather = Enum.Material.Leather, Gold = Enum.Material.Metal } },
	QueenLash = { asset = QUEENSTRAP, turned = true, at = Vector3.new(-6, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Leather = Enum.Material.Leather } },
	-- (what rises round her with the weight: client World/QueenPowers)
	QueenBloom = { asset = QUEENPOWERS, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Quartz = Enum.Material.Glass } },
	QueenPlume = { asset = QUEENPOWERS, turned = true, at = Vector3.new(-6, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Feather = Enum.Material.SmoothPlastic } },
	-- (what the people in the gym train and work with: GymPeopleConfig. StrawTop has the stand's own zero: one whole roll together)
	StrawStand = { asset = TRAINING, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Straw = CLOTH, Rope = CLOTH, Wood = WOOD } },
	StrawTop = { asset = TRAINING, turned = true, at = Vector3.new(-5, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Straw = CLOTH, Rope = CLOTH } },
	PunchPost = { asset = TRAINING, turned = true, at = Vector3.new(-10, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Wood = WOOD, Rope = CLOTH } },
	BladeRack = { asset = TRAINING, turned = true, at = Vector3.new(-17, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Wood = WOOD, Swords = WOOD } },
	Notebook = { asset = TRAINING, turned = true, at = Vector3.new(-24, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Paper = CLOTH } },
	Pencil = { asset = TRAINING, turned = true, at = Vector3.new(-27, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Wood = WOOD } },
	-- (the Gym Owner's office and what the coaches work with in their rooms: World/OwnerOffice, UpstairsRooms, CoachRoomsConfig)
	OwnerDesk = { asset = OFFICE, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	OwnerChair = { asset = OFFICE, turned = true, at = Vector3.new(-16, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	OwnerRug = { asset = OFFICE, turned = true, at = Vector3.new(-32, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	OwnerWall = { asset = OFFICE, turned = true, at = Vector3.new(-48, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	BigTrophy = { asset = OFFICE, turned = true, at = Vector3.new(-60, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	Popcorn = { asset = OFFICE, turned = true, at = Vector3.new(-66, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	Marker = { asset = OFFICE, turned = true, at = Vector3.new(-70, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	ChalkStick = { asset = OFFICE, turned = true, at = Vector3.new(-73, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	PolishCloth = { asset = OFFICE, turned = true, at = Vector3.new(-76, 0, 0), place = "Scene", scale = 1, tuck = false, materials = OFFICE_LOOKS },
	-- (the bedroom a new player wakes up in: client World/DreamScene, GAME_DESIGN §52)
	Bedroom = { asset = BEDROOM, turned = true, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	BedBlanket = { asset = BEDROOM, turned = true, at = Vector3.new(-40, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	BedHeap = { asset = BEDROOM, turned = true, at = Vector3.new(-55, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	BedClock = { asset = BEDROOM, turned = true, at = Vector3.new(-65, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	BedPhone = { asset = BEDROOM, turned = true, at = Vector3.new(-70, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	BedDoor = { asset = BEDROOM, turned = true, at = Vector3.new(-80, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Shell = WOOD, Wood = WOOD, Cloth = CLOTH, Things = WOOD, Glow = Enum.Material.Neon } },
	KingAura = { asset = KING, turned = true, at = Vector3.new(70, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Outer = Enum.Material.Neon, Inner = Enum.Material.Neon } },
	KingRing = { asset = KING, turned = true, at = Vector3.new(80, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Crest = Enum.Material.Neon } },
	CloudCurl = { asset = KING, turned = true, at = Vector3.new(90, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Cloud = CLOTH } },
	-- (Titan Fuel's can, coloured in server Economy/SetSceneProps)
	TitanCan = { asset = TITAN, at = Vector3.new(0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Fuel = Enum.Material.Neon } },
	-- (the Santa set, out of the Winter Crate)
	SantaHat = { asset = SANTA, turned = true, at = Vector3.new(0, 0, 0), place = "HeadTop", scale = 0.86, tuck = false,
		materials = { Velvet = CLOTH, Fur = CLOTH, Pom = CLOTH } },
	-- THE GOLDEN HIVE SET (Posy Hexham)
	GreatDipper = { asset = HIVE, at = Vector3.new(-4.0, 3.5, 0), place = "Back", scale = 0.80, tuck = true, upright = true,
		materials = { Shaft = WOOD, Head = WOOD, Honey = WET, Ribbon = Enum.Material.Fabric } },
	BeeCharm = { asset = HIVE, at = Vector3.new(5.0, 1.0, 0), place = "HipRight", scale = 0.62, tuck = false,
		materials = { Brass = Enum.Material.Metal, Dark = WOOD } },
	KeeperHat = { asset = HIVE, at = Vector3.new(0, 1.0, 0), place = "HeadTop", scale = 0.95, tuck = false,
		materials = { Straw = CLOTH, Net = Enum.Material.Fabric, Ribbon = Enum.Material.Fabric } },
	Bee = { asset = HIVE, at = Vector3.new(2.4, 0.7, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Fur = Enum.Material.Fabric, Dark = WOOD, Left = WET, Right = WET }, clear = { Left = 0.25, Right = 0.25 } },
	SmallBee = { asset = HIVE, at = Vector3.new(3.8, 0.7, 0), place = "Scene", scale = 1, tuck = false, materials = { All = CLOTH } },
	HexPillar = { asset = HIVE, at = Vector3.new(8.0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Wax = CLOTH, Honey = WET } },
	HoneyArc = { asset = HIVE, at = Vector3.new(11.5, 1.5, 0), place = "Scene", scale = 1, tuck = false, materials = { Honey = WET }, clear = { Honey = 0.08 } },
	HoneyCrown = { asset = HIVE, at = Vector3.new(17.0, 1.0, 0), place = "Scene", scale = 1, tuck = false, materials = { Honey = WET }, clear = { Honey = 0.05 } },
	HoneyPuddle = { asset = HIVE, at = Vector3.new(20.0, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Honey = WET } },
	HoneyDrop = { asset = HIVE, at = Vector3.new(22.6, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Honey = WET } },
	WaxBar = { asset = HIVE, at = Vector3.new(24.6, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Wax = CLOTH } },
	HiveBox = { asset = HIVE, at = Vector3.new(28.0, 0, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Box = WOOD, Green = WOOD, Dark = WOOD, Frames = CLOTH } },
	CombFrame = { asset = HIVE, at = Vector3.new(32.0, 1.4, 0), place = "Scene", scale = 1, tuck = false, materials = { Wood = WOOD, Wax = CLOTH, Honey = WET } },
	Smoker = { asset = HIVE, at = Vector3.new(34.6, 0.5, 0), place = "Scene", scale = 1, tuck = false,
		materials = { Tin = Enum.Material.Metal, Wood = WOOD, Leather = CLOTH } },
	-- (not worn: what the set's own moves are played among, client Meet/FerryMoves)
	ReedsOne = { asset = REEDS, at = Vector3.new(-1.8, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Leaves = CLOTH, Heads = CLOTH } },
	ReedsTwo = { asset = REEDS, at = Vector3.new(1.8, 0, 0), place = "Scene", scale = 1, tuck = false, materials = { Leaves = CLOTH, Heads = CLOTH } },
} :: { [string]: Prop }

return WornPropConfig
