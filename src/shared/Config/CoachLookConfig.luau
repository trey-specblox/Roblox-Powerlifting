--!strict
--[[
	CoachLookConfig
	Shared / Config

	THE COACHES' APPROVED LOOK (user 2026-12-01: "They look good", then "Yes, put them in"; CHARACTER_ART_DIRECTION.md
	§13.2): each coach is his own body (ClothesConfig.Bodies Coach*) wearing ALL of his own garments (the clothes model's
	pieces, art/scripts/build_coach_garments_04.py, each in its fixed colour below), a STANDARD Roblox head at his head
	size with the user's own face drawing on it (art/images/CoachFaceUser_<Coach>.png, from References/Coach Faces), and
	the catalog hair / hats / beards the user picked (avatar accessories are open use: any game may load them).

	Keyed by the body's name (the figure's build). MeetFigures.build puts the head, face and hair on; LifterBodyService
	dresses the garments.
]]

export type Look = {
	-- The head's size (the Humanoid's HeadScale): the coaches have big cartoon heads.
	headScale: number,
	-- The user's face drawing, a decal on the head's front.
	face: number,
	-- Catalog accessories (HumanoidDescription fields: comma-separated asset ids).
	hair: string?,
	faceAccessory: string?,
	-- Accessories moved up the head (studs), found by their mesh id: Benchamin's hair + hat sits 0.16 higher so his
	-- eyes show (user 2026-12-01: "Yea put it higher").
	raise: { [string]: number }?,
	-- Each garment piece's colour, by its name's item ("Tee" in "Tee__UpperTorso").
	colours: { [string]: Color3 },
	-- The CENTRAL print: a texture on one piece, by the piece's whole name (the garment's colour with the print on the
	-- chest; art/scripts/export_coach_02.py writes it, art/images/CoachPrint_<Coach>.png).
	prints: { [string]: number }?,
	-- Our own headwear model (made in Blender, not a catalog item): its pieces are welded to the head by their offset
	-- from the model's tiny "Headband_HeadRef" cube (the head's centre), each in `colours` by the name after "_"
	-- ("Band" in "Headband_Band"). assetId 0 = not uploaded yet (nothing is worn). fittedHeadScale: the head size it was
	-- modelled for; on a bigger or smaller head it is scaled with the head.
	headwear: { assetId: number, colours: { [string]: Color3 }, fittedHeadScale: number? }?,
}

local CoachLookConfig = {}

local BLACK = Color3.fromRGB(24, 24, 27)
local WHITE = Color3.fromRGB(240, 240, 240)
local RED = Color3.fromRGB(205, 30, 36)
local SOLE = Color3.fromRGB(30, 30, 34)

CoachLookConfig.Looks = {
	-- The gym owner (the user's own coach, with permission): bald, his grin and stubble, a fitted black tee.
	CoachOwner = {
		-- (1.21 until 2026-12-02; his body is now stretched 1.4 x 1.3 x 1.3, ClothesConfig bodyScale: the head grows less,
		-- so he reads as a big man, not a bigger copy)
		headScale = 1.36,
		face = 90036854930002,
		prints = { Tee__UpperTorso = 126275611327581 },
		-- His red sweatband from the concept sheet (user 2026-12-02: "Make ur own headband"): navy top stripe, black
		-- CENTRAL patch on the front, knot and tails at the back. art/scripts/build_owner_headband_01.py, fitted to
		-- this head as the game draws it (CoachHeadband01_Owner.glb).
		headwear = {
			assetId = 111824839445598,
			fittedHeadScale = 1.21,
			colours = {
				Band = Color3.fromRGB(205, 30, 36), Stripe = Color3.fromRGB(22, 28, 64), Patch = BLACK,
				PatchRim = WHITE, Text = WHITE, Knot = Color3.fromRGB(205, 30, 36), Tails = Color3.fromRGB(205, 30, 36),
			},
		},
		colours = {
			Tee = Color3.fromRGB(26, 26, 30), Shorts = Color3.fromRGB(26, 26, 30),
			Waistband = Color3.fromRGB(40, 40, 44), Drawstring = Color3.fromRGB(70, 70, 76),
			Sock = BLACK, ShoeUpper = BLACK, ShoeSole = SOLE, Laces = RED,
			WatchStrap = BLACK, WatchFace = Color3.fromRGB(50, 50, 55),
		},
	},
	CoachSquatavious = {
		headScale = 1.30,
		face = 74104675948168,
		hair = "12843720696", -- Yellow Spiky Anime Hair (Digito)
		colours = {
			Tank = Color3.fromRGB(250, 206, 36), Shorts = BLACK, ShortsPiping = WHITE, Waistband = BLACK,
			Drawstring = WHITE, Belt = BLACK, BeltEdge = RED, BeltStitch = WHITE, BeltHoles = Color3.fromRGB(12, 12, 14),
			BeltLever = Color3.fromRGB(175, 178, 184), KneeSleeve = BLACK, Sock = WHITE, ShoeUpper = BLACK,
			ShoeSole = SOLE, ShoeStrap = Color3.fromRGB(36, 36, 40), WristWrap = BLACK, WristWrapStripe = RED,
		},
	},
	CoachBenchamin = {
		headScale = 1.30,
		face = 113587537151543,
		-- Darker Brown Messy Hair W Basic Hat (SilverClip) (Monkeybit29), Black Stylish Beard (MAS : UGCs)
		hair = "18847669290,110662151667834",
		-- (0.31 in the game = the approved preview's 0.16: the game seats this hat 0.15 lower than the preview did)
		raise = { ["18813671935"] = 0.31 },
		prints = { Tank__UpperTorso = 80428247164543 },
		colours = {
			Tank = Color3.fromRGB(226, 46, 56), Towel = WHITE, Shorts = BLACK, Waistband = WHITE, Drawstring = WHITE,
			ElbowSleeve = BLACK, WristWrap = BLACK, WristWrapStripe = RED, ShoeUpper = BLACK, ShoeSole = WHITE,
		},
	},
	CoachSumo = {
		headScale = 1.15,
		face = 98211412848553,
		hair = "128977425250405", -- Grey Suave Slicked Back Hair (DC Universe)
		faceAccessory = "134050595089533", -- Gray Beard
		prints = { Jacket__UpperTorso = 139433190513669 },
		colours = {
			Jacket = Color3.fromRGB(40, 110, 230), JacketCollar = Color3.fromRGB(40, 110, 230), JacketStripe = WHITE,
			JacketCuff = WHITE, JacketZip = Color3.fromRGB(205, 205, 210), Lanyard = BLACK,
			Stopwatch = Color3.fromRGB(40, 40, 44), StopwatchScreen = Color3.fromRGB(150, 175, 150), Pants = BLACK,
			PantsStripe = WHITE, Waistband = BLACK, Drawstring = WHITE, Sock = WHITE, SockStripe = BLACK,
			ShoeUpper = BLACK, ShoeSole = SOLE,
		},
	},
} :: { [string]: Look }

-- A piece whose item has no colour here (a new piece added later) is worn in this.
CoachLookConfig.FallbackColour = BLACK

return CoachLookConfig
