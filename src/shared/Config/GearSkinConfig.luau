--!strict
--[[
	GearSkinConfig
	Shared / Config

	Skins: gear that is MADE OF something (GAME_DESIGN §40.3, the Lava set). User 2026-12-23: "i dont want it to be where
	its like a singlet designed as lava, i want players to wear lava in the shape as a singlet". A ShopConfig item says
	`skin = "Lava"`; the server fits the piece to the body as always, then builds the material in that shape (MuscleCrust:
	a molten layer, 3D chunks of rock, drips) instead of cloth. The body and the fit never change.

	One picture and one glow mask serve the whole set (art/scripts/make_lava_texture_02.py), in four parts:
		rock   the chunks' faces, `rockStuds` studs across the picture's width
		melt   the molten layer, once round the body across its width (`turns`), `meltStuds` studs from top to bottom
		heat   a strip from cold rock (left) to white hot (right)
		spots  flat colours for what stays metal (the belt's lever)

	APPEARANCE ONLY: a set's bonus is GearStatsConfig.Sets, read by the server.
]]

local GearSkinConfig = {}

export type Look = {
	spacing: number, height: { number }, gap: { number }, bare: { number }, lumps: number, drips: number, dripLength: { number },
	crust: { [string]: boolean }, drop: { [string]: boolean }?, keep: { [string]: boolean }?, middleClear: number?, slabs: number?,
	turns: number, fill: number?, closed: boolean?, reach: number?,
}
-- (layers of a material instead of loose rock: MuscleLaps.Look, and how often the picture repeats once round)
export type Laps = {
	band: string, width: number, height: number, profile: { { number } }, slant: number?, lean: number?,
	bands: number?, start: number?, cords: Cords?,
	drop: { [string]: boolean }?, keep: { [string]: boolean }?, edge: number?, aura: { reach: number, side: number }?, fringe: { band: string, gap: number, tall: { number }, wide: { number }, up: number, off: number, hem: number }?, calm: number?, swap: { at: number, band: string }?, from: number?, turns: number,
}
-- (solid hoops and cords over the layers: MuscleCords.Look)
export type Cords = {
	hoop: { band: string, radius: number, edge: number?, foot: number? }?,
	cord: { band: string, radius: number, pairs: number, from: number, to: number }?,
	ear: { band: string, radius: number, share: number }?,
	straps: { band: string, half: number, thick: number, front: { { number } }, back: { { number } } }?,
	marks: { band: string, thick: number, front: { any }, back: { any } }?,
	flames: { { band: string, count: number, from: number, spread: number?, tall: { number }, wide: { number }, off: number, sway: number? } }?,
	comb: { wall: string, radius: number, tall: number, cell: number?, rows: number?, honeyBand: string, waxBand: string, emptyBand: string, honey: number, wax: number, lid: number }?,
}
-- (a dress, server MuscleGown: the drawn pictures of its cloth and which real parts stand out from it)
-- (a skirt's layer: `cut` = "Crystal" or "Feather" panels, "Tulle" = one cloth all round with `count` points, nil = petals)
export type GownLayer = { count: number, turn: number, long: number, wide: number, out: number, rect: string, cut: string? }
export type Gown = {
	look: string, -- the picture of everything but the singlet, which has the skin's own
	rects: { [string]: { number } }, -- where each cloth is in it: u from, v from, u to, v to
	spots: { [string]: { number } }, -- flat colours: a place in it
	edge: { number }, -- the singlet's binding: a place in the singlet's own picture...
	sweet: { share: number, spot: { number } }?, -- ...but over the bust, this much of its width, the blouse's
	skirt: { layers: { GownLayer }, flare: number, sides: number, long: number }?,
	bow: boolean?,
	sleeves: string?, -- "Puff", "Crystal", "Feather", "Long"
	sheer: number?, -- (a long sleeve: how much of the arm shows through it)
	collar: string?, -- "Bow", "Plain", "Fur"
	boots: string?, -- the cuff: "Turned", "Fur"
	blouse: { main: Color3, trim: Color3 }, -- (its plain colours till the pictures are there)
	fur: { [string]: Fur }?, -- (kind of piece -> the fur on it: rolls round a singlet's openings and a strip down its front, a knee sleeve's top)
}
-- (studs: a roll's half width and half height, how far down a knee sleeve it looks for the cloth, half the front strip's width, a button; places in the piece's own picture)
export type Fur = { rect: { number }, gold: { number }, around: number, wide: number, high: number, deep: number, strip: number, button: number }
-- A set's own lever belt (server MuscleGown.belt): the picture, half a strap in it, the badge's face, and flat colours for the rest.
export type Belt = { look: string, rect: { number }, badge: { number }, spots: { [string]: { number } } }

export type Skin = {
	-- Its SurfaceAppearance in ServerStorage.GearLooks (default.project.json: the picture and glow mask ids), and whether
	-- those pictures are uploaded yet (until then the piece is plain cloth in its own colours).
	look: string,
	ready: boolean,
	-- How strongly it glows: at rest, and at the top of each slow breath (client World/GearGlow). Tinted.
	strength: number,
	breath: number,
	breathSeconds: number,
	tint: Color3,
	-- The plain colour of each kind of piece: what shows for the moment its pictures are not there yet (never white).
	plain: { [string]: Color3 },
	-- Where each part of the picture is (v from, v to), and its scale.
	rock: { number },
	rockStuds: number,
	melt: { number },
	meltStuds: number,
	heat: number,
	spots: { [string]: { number } },
	-- How each kind of piece is built (MuscleCrust.Look).
	pieces: { [string]: Look },
	-- ...or, for a skin made of layers: how each kind is lapped, and where each material's row is (v from, v to).
	laps: { [string]: Laps }?,
	bands: { [string]: { number } }?,
	-- ...or, for a skin that is armour: the size of its scales, plates and trims (server MuscleArmour.Look).
	armour: { [string]: { kind: string, scale: { wide: number, long: number, row: number, high: number }, plate: number, trim: number, rim: number, turns: number } }?,
	-- ...or, for a skin that is a dress: the drawn cloth and its parts.
	gown: Gown?,
	-- ...and its own leather on the lever belt (nil = as `pieces` says, or a plain black one).
	belt: Belt?,
	-- (both sides of it are drawn: a skirt, feathers that hang free)
	twoSided: boolean?,
	-- The plain shirt's colours under this singlet, instead of the player's own.
	shirt: { main: Color3, trim: Color3 }?,
	-- What a coat's cloth, lining and rope are made of (server MuscleSkin.cloth): the band, the part of it, its height in studs.
	coat: { [string]: { band: string, from: number, to: number, tall: number } }?,
	-- Sparks rising off the belt and the singlet (the Lava set's embers).
	embers: boolean?,
	-- Black smoke rising off the singlet and the belt (the Last Eclipse set).
	smoke: boolean?,
	-- Thin gold wisps rising off every piece (the Gold Gale set).
	gale: boolean?,
	-- Tall white-gold flames behind every piece and jade sparks over it (the Skyfire set).
	surge: boolean?,
	-- A ring of low flame on the floor with white swan feathers in it (Brunhild's dresses; client World/QueenAura).
	regal: boolean?,
	-- MODES (Brunhild; the user, 2026-12-25: "make it where the gear changes modes. Like one default mode, then a mode for squat,
	-- then bench, then deadlift"): lift -> the skin its singlet, sleeves and wraps change into for that lift (server GearModes).
	-- Looks only. The belt changes with it: the same lever belt in each dress's own leather.
	modes: { [string]: string }?,
}

-- On every skinned part (its look is a SurfaceAppearance of this name inside it).
GearSkinConfig.Tag = "GearSkin"
-- (the skin's name, on the same part)
GearSkinConfig.SkinAttribute = "SkinName"
GearSkinConfig.AppearanceName = "GearSkinLook"
GearSkinConfig.LooksFolder = "GearLooks"
-- (on a character whose gear has modes: the lift it is dressed for just now, nil = the default mode. Server GearModes writes it)
GearSkinConfig.ModeAttribute = "GearMode"
-- (no lift: her miss, the dress has crumbled to a plain singlet, client Meet/QueenFail. What is left of the set: server LifterBodyService)
GearSkinConfig.AsleepMode = "Asleep"
GearSkinConfig.AsleepCloth = { main = Color3.fromRGB(142, 118, 104), piping = Color3.fromRGB(104, 84, 74) }
-- (on the character, server time: a new outfit is not shown before it, client World/MuscleWearGate)
GearSkinConfig.NotBeforeAttribute = "WearNotBefore"
-- (in ReplicatedStorage: a copy of every mode's look, so a player's game can load its pictures before the first change)
GearSkinConfig.ModeLooksFolder = "GearModeLooks"

local ROWS = 1024
local function spot(i: number): { number }
	return { (i - 0.5) / 8, 1014 / ROWS }
end

-- (a part of a dress's picture, three pixels in from its edges)
local function part(u0: number, v0: number, u1: number, v1: number): { number }
	return { (u0 + 3) / ROWS, (v0 + 3) / ROWS, (u1 - 3) / ROWS, (v1 - 3) / ROWS }
end
-- (a band of the Last Ferry picture, a pixel in from its edges)
local function band(from: number, to: number): { number }
	return { (from + 2) / ROWS, (to - 2) / ROWS }
end
-- One turn of cloth: thin at the top, thick and rounded at its lower edge. And one coil of rope: half a circle.
local CLOTH = { { 0, 0.12 }, { 0.86, 1 }, { 1, 0.86 } }
local COIL = { { 0, 0 }, { 0.25, 0.9 }, { 0.75, 0.9 }, { 1, 0 } }
-- The Gold Gale cloak's black lines (our own: a ring with one gust curling up in it, and the lines that run from it over the
-- chest and down the thighs; a bigger gust on the back). Only shapes, laid on by server MuscleCords.
local GALE_FRONT = {
	{ x = 0, y = 0.375, half = 0.075, closed = true, points = { 0.4, 0, 0.39, 0.089, 0.36, 0.174, 0.313, 0.249, 0.249, 0.313, 0.174, 0.36, 0.089, 0.39, 0, 0.4, -0.089, 0.39, -0.174, 0.36, -0.249, 0.313, -0.313, 0.249, -0.36, 0.174, -0.39, 0.089, -0.4, 0, -0.39, -0.089, -0.36, -0.174, -0.313, -0.249, -0.249, -0.313, -0.174, -0.36, -0.089, -0.39, -0, -0.4, 0.089, -0.39, 0.174, -0.36, 0.249, -0.313, 0.313, -0.249, 0.36, -0.174, 0.39, -0.089 } },
	{ x = 0, y = 0.375, half = 0.05, points = { 0.028, 0.012, 0.029, 0.029, 0.02, 0.048, 0.001, 0.063, -0.027, 0.069, -0.058, 0.061, -0.087, 0.04, -0.106, 0.005, -0.11, -0.039, -0.096, -0.085, -0.061, -0.125, -0.011, -0.15, 0.05, -0.153, 0.111, -0.131, 0.162, -0.085, 0.193, -0.019, 0.196, 0.058, 0.169, 0.134, 0.111, 0.197, 0.03, 0.235, -0.063, 0.24, -0.155, 0.207, -0.231, 0.139 } },
}
local GALE_BACK = {
	{ x = 0, y = 0.3, half = 0.06, points = { 0.018, 0.047, 0.002, 0.064, -0.023, 0.074, -0.054, 0.073, -0.086, 0.059, -0.114, 0.031, -0.132, -0.009, -0.134, -0.057, -0.118, -0.107, -0.082, -0.152, -0.03, -0.184, 0.035, -0.197, 0.104, -0.187, 0.17, -0.151, 0.223, -0.092, 0.255, -0.014, 0.258, 0.074, 0.231, 0.163, 0.172, 0.241, 0.088, 0.297, -0.016, 0.323, -0.126, 0.313, -0.231, 0.264, -0.317, 0.18, -0.372, 0.069, -0.387, -0.06, -0.358, -0.19, -0.285, -0.307, -0.174, -0.396, -0.035, -0.445, 0.117, -0.445 } },
}
-- The floor of honeycomb: level.
local FLAT = { { 0, 1 }, { 1, 1 } }
-- A drum's shell between two hoops: swells a little in the middle.
local BARREL = { { 0, 0.15 }, { 0.18, 0.7 }, { 0.5, 1 }, { 0.82, 0.7 }, { 1, 0.15 } }

-- (every dress's picture is laid out the same way: art/scripts/make_rose_queen_textures_01.py, make_queen_dresses_textures_01.py)
local GOWN_RECTS = {
	Petal1 = part(0, 0, 256, 384), Petal2 = part(256, 0, 512, 384), Petal3 = part(512, 0, 768, 384), Satin = part(768, 0, 1024, 384),
	Blouse = part(0, 384, 384, 768), Knees = part(384, 384, 704, 768), Boot = part(704, 384, 1024, 768), Wrists = part(0, 768, 384, 960),
	GoldSatin = part(384, 768, 512, 960), -- (the winter dress: its fur)
}
local GOWN_SPOTS = { Gold = { 544 / ROWS, 800 / ROWS }, Boot = { 608 / ROWS, 800 / ROWS }, BootTrim = { 672 / ROWS, 800 / ROWS }, Sole = { 736 / ROWS, 800 / ROWS },
	Ivory = { 800 / ROWS, 800 / ROWS } }

-- (each dress's belt, in the free corner of its parts picture: art/scripts/make_set_belts_01.py)
local function gownBelt(look: string): Belt
	return { look = look, rect = part(512, 832, 1024, 1024), badge = part(832, 768, 960, 832),
		spots = { Lever = GOWN_SPOTS.Gold, Stitch = GOWN_SPOTS.Gold, Bright = { 976 / ROWS, 784 / ROWS }, Holes = { 976 / ROWS, 816 / ROWS },
			Lining = { 1008 / ROWS, 800 / ROWS } } }
end
-- (Sun Wukong's: a picture of its own, 1024 x 256)
local KING_BELT: Belt = {
	look = "KingBelt", rect = { 3 / 1024, 2 / 256, 1021 / 1024, 190 / 256 }, badge = { 3 / 1024, 195 / 256, 125 / 1024, 253 / 256 },
	spots = { Lever = { 160 / 1024, 224 / 256 }, Stitch = { 160 / 1024, 224 / 256 }, Bright = { 224 / 1024, 224 / 256 },
		Holes = { 288 / 1024, 224 / 256 }, Lining = { 352 / 1024, 224 / 256 } },
}

-- A CRATE FIT (GAME_DESIGN §35.12): a singlet, belt, sleeves and wraps in painted cloth, by the dress system without a dress (the same
-- picture layout, art/scripts/make_crate_looks_01.py). The player keeps their own kind of shirt (in the fit's colour
-- unless they picked one) and their own shoes.
local function crateFit(name: string, cloth: Color3, leather: Color3, tee: Color3, glow: number?, breath: number?): Skin
	return {
		look = name, belt = gownBelt(name .. "Parts"), ready = true,
		strength = glow or 0, breath = breath or 0, breathSeconds = 4.5, tint = Color3.new(1, 1, 1),
		plain = { Singlet = cloth, Belt = leather, Knees = cloth, Wrists = cloth, Cloth = cloth },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, pieces = {}, -- (not used by painted cloth)
		shirt = { main = tee, trim = tee:Lerp(Color3.new(), 0.08) },
		gown = { look = name .. "Parts", rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS }, blouse = { main = tee, trim = tee } },
	}
end

GearSkinConfig.Skins = {
	-- The ten in the ordinary gear crates (user 2027-01-01). Deep Space and Stained Glass, the Epics, glow a little.
	Chalk = crateFit("Chalk", Color3.fromRGB(50, 52, 60), Color3.fromRGB(50, 52, 60), Color3.fromRGB(70, 72, 80)),
	GymClass = crateFit("GymClass", Color3.fromRGB(150, 153, 160), Color3.fromRGB(44, 160, 132), Color3.fromRGB(214, 212, 206)),
	Denim = crateFit("Denim", Color3.fromRGB(40, 66, 118), Color3.fromRGB(158, 96, 46), Color3.fromRGB(214, 212, 206)),
	Melon = crateFit("Melon", Color3.fromRGB(232, 62, 84), Color3.fromRGB(70, 140, 62), Color3.fromRGB(214, 212, 206)),
	Camo = crateFit("Camo", Color3.fromRGB(88, 116, 56), Color3.fromRGB(88, 116, 56), Color3.fromRGB(66, 78, 48)),
	PitLane = crateFit("PitLane", Color3.fromRGB(238, 104, 18), Color3.fromRGB(20, 21, 26), Color3.fromRGB(26, 27, 32)),
	Blossom = crateFit("Blossom", Color3.fromRGB(96, 48, 112), Color3.fromRGB(66, 36, 96), Color3.fromRGB(214, 204, 210)),
	Koi = crateFit("Koi", Color3.fromRGB(12, 104, 126), Color3.fromRGB(10, 70, 104), Color3.fromRGB(214, 212, 206)),
	Space = crateFit("Space", Color3.fromRGB(26, 18, 58), Color3.fromRGB(20, 14, 46), Color3.fromRGB(22, 20, 44), 0.55, 1.0),
	Glass = crateFit("Glass", Color3.fromRGB(150, 60, 110), Color3.fromRGB(60, 50, 70), Color3.fromRGB(34, 34, 42), 0.55, 1.0),
	Lava = {
		look = "Lava",
		embers = true,
		ready = true, -- (art/ui/lava/lava_colour.png and lava_glow.png, ids in default.project.json)
		strength = 1.6,
		breath = 2.6,
		breathSeconds = 3.6,
		tint = Color3.fromRGB(255, 170, 110),
		plain = { Singlet = Color3.fromRGB(52, 40, 38), Belt = Color3.fromRGB(52, 40, 38), Knees = Color3.fromRGB(52, 40, 38), Wrists = Color3.fromRGB(52, 40, 38), Cloth = Color3.fromRGB(52, 40, 38) },
		rock = { 0, 512 / ROWS },
		rockStuds = 4,
		melt = { 528 / ROWS, 944 / ROWS },
		meltStuds = 4.2,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {
			Singlet = { spacing = 0.44, height = { 0.05, 0.13 }, gap = { 0.045, 0.085 }, bare = { 0.0, 0.10 }, lumps = 0.04, drips = 1.8,
				dripLength = { 0.10, 0.34 }, crust = { Main = true, Panel = true, Piping = true }, middleClear = 0.5, turns = 1 },
			-- (cast in big thick slabs with thin seams, so it stands out from the singlet)
			Belt = { spacing = 0.46, height = { 0.09, 0.13 }, gap = { 0.045, 0.015 }, bare = { 0, 0 }, lumps = 0.02, drips = 0, slabs = 0.52,
				dripLength = { 0.05, 0.16 }, crust = { Outer = true }, drop = { Stitch = true, Holes = true },
				keep = { Lever = true, Bright = true, Badge = true }, middleClear = 0.45, turns = 1 },
			Knees = { spacing = 0.36, height = { 0.045, 0.11 }, gap = { 0.04, 0.075 }, bare = { 0.0, 0.08 }, lumps = 0.03, drips = 1.8,
				dripLength = { 0.08, 0.26 }, crust = { Body = true, Stripes = true, Accent = true, Edge = true }, turns = 0.5 },
			Wrists = { spacing = 0.30, height = { 0.04, 0.10 }, gap = { 0.035, 0.06 }, bare = { 0.0, 0.05 }, lumps = 0.025, drips = 1.4,
				dripLength = { 0.05, 0.16 }, crust = { Body = true, Stripes = true, Tail = true }, turns = 0.5 },
		},
	},
	-- THE LAST FERRY SET (our own character's, References/Last Ferry Set Design.md): sailcloth, tarred rope, ferry planks
	-- and oilcloth, each built in 3D layers (server MuscleLaps). Only the lantern light between the planks glows.
	Ferry = {
		look = "Ferry",
		ready = true, -- (art/ui/ferry/ferry_colour.png and ferry_glow.png, ids in default.project.json)
		strength = 1.2,
		breath = 1.9,
		breathSeconds = 4.8,
		tint = Color3.fromRGB(255, 190, 110),
		plain = { Singlet = Color3.fromRGB(38, 66, 68), Belt = Color3.fromRGB(112, 78, 50), Knees = Color3.fromRGB(196, 178, 142), Wrists = Color3.fromRGB(142, 108, 70), Cloth = Color3.fromRGB(38, 66, 68) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {},
		coat = { Main = { band = "Oilcloth", from = 0.36, to = 0.76, tall = 1.1 }, Lining = { band = "Sail", from = 0.04, to = 0.70, tall = 1.2 },
			Rope = { band = "Rope", from = 0.02, to = 0.98, tall = 0.16 } },
		bands = { Timber = band(0, 248), Sail = band(256, 504), Oilcloth = band(512, 760), Rope = band(768, 944) },
		laps = {
			Singlet = { band = "Oilcloth", width = 0.78, height = 0.085, profile = CLOTH, lean = 0.6, calm = 0.3, from = 0.55, turns = 2 },
			Belt = { band = "Timber", width = 0.17, height = 0.085, profile = { { 0, 0.05 }, { 0.10, 0.42 }, { 0.90, 1 }, { 1, 0.85 } }, edge = 0.9,
				drop = { Stitch = true, Holes = true }, keep = { Lever = true, Bright = true, Badge = true }, turns = 2 },
			Knees = { band = "Sail", width = 0.34, height = 0.075, profile = CLOTH, slant = 1, turns = 1 },
			Wrists = { band = "Rope", width = 0.16, height = 0.075, profile = COIL, slant = 1, turns = 1 },
		},
	},
	-- THE FULL VOLUME SET (our own character's, References/Full Volume Set Design.md): a drum in the shape of each piece:
	-- magenta shell or cream skin, brass hoops standing proud, white cord in V's with leather ears (server MuscleCords).
	-- Only the thin line under each hoop glows.
	Drum = {
		look = "Drum",
		ready = true, -- (art/ui/drum/drum_colour.png and drum_glow.png, ids in default.project.json)
		strength = 0.9,
		breath = 1.9,
		breathSeconds = 2.4,
		tint = Color3.fromRGB(255, 120, 205),
		plain = { Singlet = Color3.fromRGB(196, 32, 128), Belt = Color3.fromRGB(196, 32, 128), Knees = Color3.fromRGB(226, 208, 176), Wrists = Color3.fromRGB(176, 120, 48), Cloth = Color3.fromRGB(54, 26, 66) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {},
		coat = { Main = { band = "Wool", from = 0.04, to = 0.96, tall = 0.9 }, Lining = { band = "Skin", from = 0.04, to = 0.96, tall = 0.9 },
			Rope = { band = "Brass", from = 0.02, to = 0.3, tall = 0.16 } },
		bands = { Shell = band(0, 248), Skin = band(256, 376), Wool = band(384, 504), Brass = band(512, 760), Cord = band(768, 944) },
		laps = {
			Singlet = { band = "Shell", width = 1, height = 0.075, profile = BARREL, bands = 4, start = 0.17, calm = 0.2, turns = 2,
				cords = { hoop = { band = "Brass", radius = 0.055, edge = 0, foot = 0.09 }, cord = { band = "Cord", radius = 0.034, pairs = 8, from = 0.1, to = 0.9 },
					ear = { band = "Wool", radius = 0.062, share = 0.2 } } },
			Belt = { band = "Shell", width = 1, height = 0.05, profile = BARREL, bands = 1, turns = 2,
				drop = { Stitch = true, Holes = true }, keep = { Lever = true, Bright = true, Badge = true },
				cords = { hoop = { band = "Brass", radius = 0.062, edge = 0.04 }, cord = { band = "Cord", radius = 0.03, pairs = 11, from = 0.14, to = 0.86 },
					ear = { band = "Wool", radius = 0.055, share = 0.24 } } },
			Knees = { band = "Skin", width = 1, height = 0.05, profile = { { 0, 0.15 }, { 0.5, 1 }, { 1, 0.15 } }, bands = 2, turns = 1,
				cords = { hoop = { band = "Brass", radius = 0.05, edge = 0.05 }, cord = { band = "Cord", radius = 0.028, pairs = 6, from = 0.12, to = 0.88 },
					ear = { band = "Wool", radius = 0.05, share = 0.22 } } },
			Wrists = { band = "Brass", width = 0.17, height = 0.085, profile = COIL, turns = 1 },
		},
	},
	-- THE LAST ECLIPSE SET (Ryo Tachi's final form, References/Ryo Tachi (Ichigo) Study.md): slate bandages bound round the body
	-- and black aura licking up over them. Only a thin violet edge on the aura glows.
	Ryo = {
		look = "Ryo",
		smoke = true,
		ready = true, -- (art/ui/ryo/ryo_colour.png and ryo_glow.png, ids in default.project.json)
		strength = 0.7,
		breath = 1.7,
		breathSeconds = 3.4,
		tint = Color3.fromRGB(120, 100, 255),
		plain = { Singlet = Color3.fromRGB(96, 110, 122), Belt = Color3.fromRGB(12, 12, 17), Knees = Color3.fromRGB(96, 110, 122), Wrists = Color3.fromRGB(96, 110, 122), Cloth = Color3.fromRGB(12, 12, 17) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {},
		coat = { Main = { band = "Aura", from = 0.04, to = 0.96, tall = 1.3 }, Lining = { band = "Aura", from = 0.04, to = 0.96, tall = 1.3 },
			Rope = { band = "Aura", from = 0.04, to = 0.2, tall = 0.2 } },
		bands = { Wrap = band(0, 248), Aura = band(256, 504), Tongue = band(512, 760), Strip = band(768, 944) },
		laps = {
			Singlet = { band = "Wrap", width = 0.46, height = 0.05, profile = CLOTH, lean = 0.22, calm = 0.2, turns = 2, swap = { at = 0.545, band = "Aura" },
				cords = {
					straps = { band = "Strip", half = 0.125, thick = 0.045,
						front = { { -1.3, 0.10, 1.1, 0.36, 0.5 }, { 1.3, 0.16, -1.1, 0.46, -0.4 }, { -1.2, 0.34, 1.1, 0.50, 0.6 } },
						back = { { 1.3, 0.10, -1.1, 0.40, 0.4 }, { -1.3, 0.20, 1.1, 0.48, -0.5 } } },
					flames = { { band = "Tongue", count = 24, from = 0.575, spread = 0.012, tall = { 0.30, 1.35 }, wide = { 0.46, 0.66 }, off = 0.05, sway = 0.55 } },
				} },
			Belt = { band = "Aura", width = 1, height = 0.012, profile = FLAT, bands = 1, turns = 2,
				drop = { Stitch = true, Holes = true }, keep = { Lever = true, Bright = true, Badge = true },
				cords = { flames = { { band = "Tongue", count = 20, from = 0.24, spread = 0.05, tall = { 0.22, 0.95 }, wide = { 0.50, 0.68 }, off = 0.03, sway = 0.6 } } } },
			Knees = { band = "Wrap", width = 0.32, height = 0.055, profile = CLOTH, lean = 0.18, calm = 0.12, turns = 1, swap = { at = 0.70, band = "Aura" },
				cords = { flames = { { band = "Tongue", count = 12, from = 0.76, spread = 0.02, tall = { 0.20, 0.95 }, wide = { 0.40, 0.54 }, off = 0.02, sway = 0.6 } } } },
			Wrists = { band = "Wrap", width = 0.24, height = 0.05, profile = CLOTH, lean = 0.18, calm = 0.12, turns = 1, swap = { at = 0.72, band = "Aura" },
				cords = { flames = { { band = "Tongue", count = 9, from = 0.78, spread = 0.02, tall = { 0.14, 0.62 }, wide = { 0.30, 0.42 }, off = 0.02, sway = 0.6 } } } },
		},
	},
	-- THE GOLD GALE SET (References/Haruki Senpu (Naruto) Study.md): a cloak of orange light, worn in the shape of each piece, with
	-- flames for edges and an aura off the whole outline (user 2026-12-24: "like a cloak singlet"; the first version, bands of
	-- gold wound over black, was rejected). Paid by Haruki Senpu's quest line, never sold.
	Senpu = {
		look = "Senpu",
		ready = true, -- (art/ui/senpu/senpu_colour.png, _glow, _rough, ids in default.project.json)
		gale = true,
		strength = 0.2,
		breath = 0.5,
		breathSeconds = 2.6,
		tint = Color3.fromRGB(255, 96, 10),
		plain = { Singlet = Color3.fromRGB(255, 140, 24), Belt = Color3.fromRGB(22, 22, 26), Knees = Color3.fromRGB(255, 184, 40), Wrists = Color3.fromRGB(255, 184, 40), Cloth = Color3.fromRGB(255, 184, 40) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {},
		bands = { Cloak = band(0, 248), Night = band(256, 504), Tongue = band(512, 760), Ribbon = band(768, 944) },
		laps = {
			Singlet = { band = "Cloak", width = 1, height = 0.03, profile = FLAT, bands = 1, calm = 0.12, turns = 1, aura = { reach = 0.55, side = 0.45 },
				cords = { marks = { band = "Night", thick = 0.022, front = GALE_FRONT, back = GALE_BACK } } },
			Belt = { band = "Night", width = 1, height = 0.012, profile = FLAT, bands = 1, turns = 2,
				drop = { Stitch = true, Holes = true }, keep = { Lever = true, Bright = true, Badge = true },
				cords = { hoop = { band = "Ribbon", radius = 0.065, edge = 0.03 } } },
			Knees = { band = "Cloak", width = 1, height = 0.03, profile = FLAT, bands = 1, calm = 0.06, turns = 1, aura = { reach = 0.42, side = 0.45 },
				cords = {} },
			Wrists = { band = "Cloak", width = 1, height = 0.03, profile = FLAT, bands = 1, calm = 0.06, turns = 1, aura = { reach = 0.30, side = 0.45 },
				cords = {} },
		},
	},
	-- THE GOLDEN KING SET (Sun Wukong, References/Sun Wukong Study.md; the user, 2026-12-25: "2, king armour"): crimson
	-- plates, gold scales, cloud curls and jade stones, all of it 3D metal in the shape of each piece (server MuscleArmour).
	-- No picture lies on the body: the flame gear before it was turned down for that. Only the jade glows. The belt is a
	-- lever belt in crimson leather with gold clouds and jade.
	KingArmour = {
		look = "KingArmour",
		belt = KING_BELT,
		ready = true, -- (art/ui/wukong/king_colour.png, _metal, _rough, _glow, ids in default.project.json)
		strength = 0.5,
		breath = 1.2,
		breathSeconds = 3.4,
		tint = Color3.fromRGB(120, 255, 190),
		plain = { Singlet = Color3.fromRGB(206, 140, 36), Belt = Color3.fromRGB(150, 10, 20), Knees = Color3.fromRGB(206, 140, 36), Wrists = Color3.fromRGB(206, 140, 36), Cloth = Color3.fromRGB(168, 12, 20) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4), Outer = spot(5), Lining = spot(8), Stitch = spot(6) },
		pieces = {},
		bands = { Gold = band(0, 248), Lacquer = band(256, 504), Scale = band(512, 760), Under = band(768, 944) },
		armour = {
			Singlet = { kind = "Singlet", scale = { wide = 0.25, long = 0.27, row = 0.155, high = 0.034 }, plate = 0.085, trim = 0.036, rim = 0.046, turns = 1 },
			Knees = { kind = "Knee", scale = { wide = 0.21, long = 0.22, row = 0.125, high = 0.028 }, plate = 0.072, trim = 0.031, rim = 0.038, turns = 1 },
			Wrists = { kind = "Wrist", scale = { wide = 0.17, long = 0.175, row = 0.10, high = 0.022 }, plate = 0.056, trim = 0.024, rim = 0.028, turns = 1 },
		},
	},
	-- LIVING STONE: living rock grown over the body, in big pale slabs, jade deep in thin seams, nothing drips. NOBODY WEARS
	-- IT: made for Sun Wukong and turned down by the user (2026-12-25), kept for a later character.
	LivingStone = {
		look = "LivingStone",
		ready = true, -- (art/ui/wukong/wukong_colour.png and wukong_glow.png, ids in default.project.json)
		strength = 1.0,
		breath = 1.6,
		breathSeconds = 4.4,
		tint = Color3.fromRGB(110, 255, 190),
		plain = { Singlet = Color3.fromRGB(128, 128, 122), Belt = Color3.fromRGB(22, 22, 23), Knees = Color3.fromRGB(128, 128, 122), Wrists = Color3.fromRGB(128, 128, 122), Cloth = Color3.fromRGB(128, 128, 122) },
		rock = { 0, 512 / ROWS },
		rockStuds = 4,
		melt = { 528 / ROWS, 944 / ROWS },
		meltStuds = 4.2,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4), Outer = spot(5), Lining = spot(8), Stitch = spot(7) },
		pieces = {
			Singlet = { closed = true, reach = 1.35, fill = 0.55, spacing = 0.46, height = { 0.06, 0.13 }, gap = { 0.018, 0.028 }, bare = { 0, 0 }, lumps = 0.02, drips = 0,
				dripLength = { 0, 0 }, crust = { Main = true, Panel = true, Piping = true }, turns = 1 },
			-- (a plain black 10 mm lever belt: it stays leather, no rock on it)
			Belt = { spacing = 0.5, height = { 0.01, 0.01 }, gap = { 0.02, 0.02 }, bare = { 1, 1 }, lumps = 0, drips = 0,
				dripLength = { 0, 0 }, crust = {}, keep = { Outer = true, Lining = true, Stitch = true, Holes = true, Lever = true, Bright = true, Badge = true }, turns = 1 },
			Knees = { closed = true, reach = 1.35, fill = 0.55, spacing = 0.34, height = { 0.04, 0.085 }, gap = { 0.016, 0.025 }, bare = { 0, 0 }, lumps = 0.015, drips = 0,
				dripLength = { 0, 0 }, crust = { Body = true, Stripes = true, Accent = true, Edge = true }, turns = 0.5 },
			Wrists = { closed = true, reach = 1.35, fill = 0.55, spacing = 0.27, height = { 0.03, 0.065 }, gap = { 0.014, 0.02 }, bare = { 0, 0 }, lumps = 0.01, drips = 0,
				dripLength = { 0, 0 }, crust = { Body = true, Stripes = true, Tail = true }, turns = 0.5 },
		},
	},
	-- BRUNHILD, HER DEFAULT MODE: THE ROSE QUEEN, a dress (server MuscleGown; the user approved the picture
	-- art/ui/women/brunhild_outfits_03.png 2026-12-25, "Build them"): a rose-red velvet bodice with gold embroidery over an ivory blouse with
	-- puff sleeves, a skirt of big rose petals, a satin bow at the back, laced boots. Two looks before it were turned down: "just looks like
	-- a recolor of the sun wukong", then "it just looks like its glued on". The pattern is in the cloth, only real parts of a dress stand out.
	RoseQueen = {
		look = "RoseQueen",
		regal = true,
		belt = gownBelt("RoseQueenParts"),
		ready = true, -- (art/scripts/make_rose_queen_textures_01.py, ids in default.project.json)
		strength = 0,
		breath = 0,
		breathSeconds = 4.0,
		tint = Color3.fromRGB(255, 255, 255),
		shirt = { main = Color3.fromRGB(214, 192, 154), trim = Color3.fromRGB(206, 160, 74) },
		twoSided = true,
		plain = { Singlet = Color3.fromRGB(128, 14, 36), Belt = Color3.fromRGB(112, 14, 34), Knees = Color3.fromRGB(116, 12, 32), Wrists = Color3.fromRGB(116, 12, 32), Cloth = Color3.fromRGB(128, 14, 36),
			Skirt = Color3.fromRGB(196, 46, 84), Boots = Color3.fromRGB(212, 190, 152) },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, -- (not used by a dress)
		pieces = {},
		gown = {
			look = "RoseQueenParts",
			rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS },
			sweet = { share = 0.40, spot = { 72 / ROWS, 1000 / ROWS } },
			skirt = { flare = 0.60, sides = 0.30, long = 0.12, layers = {
				{ count = 9, turn = 0.5, long = 1.0, wide = 0.66, out = 0, rect = "Petal3" },
				{ count = 9, turn = 0, long = 0.84, wide = 0.68, out = 0.075, rect = "Petal2" },
				{ count = 8, turn = 0.5, long = 0.60, wide = 0.70, out = 0.15, rect = "Petal1" },
			} },
			bow = true, sleeves = "Puff", collar = "Bow", boots = "Turned",
			blouse = { main = Color3.fromRGB(214, 192, 154), trim = Color3.fromRGB(206, 160, 74) },
		},
		modes = { Squat = "CrystalPrincess", Bench = "WinterAurora", Deadlift = "SwanMaiden" },
	},
	-- THE SANTA SET, out of the Winter Crate (the user, 2026-12-27: "add Christmas's themed gear as well"; picture first: art/ui/winter/
	-- santa_concept_01.png): red velvet with gold thread and white fur, candy cane sleeves and wraps, a holly belt. The dress system without a dress.
	Santa = {
		look = "Santa",
		belt = gownBelt("SantaParts"),
		ready = true, -- (art/scripts/make_santa_textures_01.py, ids in default.project.json)
		strength = 0,
		breath = 0,
		breathSeconds = 4.0,
		tint = Color3.fromRGB(255, 255, 255),
		plain = { Singlet = Color3.fromRGB(140, 14, 24), Belt = Color3.fromRGB(14, 74, 42), Knees = Color3.fromRGB(176, 90, 92), Wrists = Color3.fromRGB(176, 90, 92), Cloth = Color3.fromRGB(140, 14, 24),
			Boots = Color3.fromRGB(28, 27, 30) },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, -- (not used by a dress)
		pieces = {},
		gown = {
			look = "SantaParts",
			rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS },
			boots = "Fur",
			blouse = { main = Color3.fromRGB(250, 250, 250), trim = Color3.fromRGB(236, 236, 238) },
			fur = {
				Singlet = { rect = part(196, 982, 1020, 1022), gold = { 120 / ROWS, 1000 / ROWS }, around = 56, wide = 0.105, high = 0.075, deep = 0, strip = 0.15, button = 0.075 },
				Knees = { rect = GOWN_RECTS.GoldSatin, gold = GOWN_SPOTS.Gold, around = 36, wide = 0.10, high = 0.08, deep = 0.16, strip = 0, button = 0 },
			},
		},
	},
	-- BRUNHILD'S SQUAT DRESS, THE CRYSTAL PRINCESS: cut pink facets with rose-gold seams, crystal panels for a skirt and low on the arms
	CrystalPrincess = {
		look = "CrystalPrincess",
		regal = true,
		belt = gownBelt("CrystalPrincessParts"),
		ready = true, -- (art/scripts/make_queen_dresses_textures_01.py, ids in default.project.json)
		strength = 0,
		breath = 0,
		breathSeconds = 4.0,
		tint = Color3.fromRGB(255, 255, 255),
		shirt = { main = Color3.fromRGB(206, 146, 162), trim = Color3.fromRGB(206, 132, 104) },
		twoSided = true,
		plain = { Singlet = Color3.fromRGB(206, 130, 156), Belt = Color3.fromRGB(176, 84, 112), Knees = Color3.fromRGB(134, 64, 82), Wrists = Color3.fromRGB(134, 64, 82), Cloth = Color3.fromRGB(206, 130, 156),
			Skirt = Color3.fromRGB(214, 150, 172), Boots = Color3.fromRGB(192, 114, 138) },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, -- (not used by a dress)
		pieces = {},
		gown = {
			look = "CrystalPrincessParts",
			rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS },
			sweet = { share = 0.40, spot = { 72 / ROWS, 1000 / ROWS } },
			skirt = { flare = 0.6, sides = 0.3, long = 0.14, layers = {
				{ count = 9, turn = 0.5, long = 1.0, wide = 0.62, out = 0, rect = "Petal3", cut = "Crystal" },
				{ count = 9, turn = 0, long = 0.85, wide = 0.62, out = 0.07, rect = "Petal2", cut = "Crystal" },
				{ count = 8, turn = 0.5, long = 0.62, wide = 0.64, out = 0.14, rect = "Petal1", cut = "Crystal" },
			} },
			sleeves = "Crystal", collar = "Plain", boots = "Turned",
			blouse = { main = Color3.fromRGB(206, 146, 162), trim = Color3.fromRGB(206, 132, 104) },
		},
	},
	-- BRUNHILD'S BENCH DRESS, THE WINTER AURORA: ice blue, lilac and mint, snowflake lace, sheer long sleeves, a floating tulle skirt, white fur
	WinterAurora = {
		look = "WinterAurora",
		regal = true,
		belt = gownBelt("WinterAuroraParts"),
		ready = true, -- (art/scripts/make_queen_dresses_textures_01.py, ids in default.project.json)
		strength = 0,
		breath = 0,
		breathSeconds = 4.0,
		tint = Color3.fromRGB(255, 255, 255),
		shirt = { main = Color3.fromRGB(172, 184, 218), trim = Color3.fromRGB(206, 214, 236) },
		twoSided = true,
		plain = { Singlet = Color3.fromRGB(146, 156, 212), Belt = Color3.fromRGB(112, 150, 206), Knees = Color3.fromRGB(82, 86, 160), Wrists = Color3.fromRGB(82, 86, 160), Cloth = Color3.fromRGB(146, 156, 212),
			Skirt = Color3.fromRGB(158, 152, 212), Boots = Color3.fromRGB(196, 200, 216) },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, -- (not used by a dress)
		pieces = {},
		gown = {
			look = "WinterAuroraParts",
			rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS },
			sweet = { share = 0.40, spot = { 72 / ROWS, 1000 / ROWS } },
			skirt = { flare = 0.66, sides = 0.34, long = 0.13, layers = {
				{ count = 7, turn = 0, long = 1.0, wide = 1, out = 0, rect = "Petal3", cut = "Tulle" },
				{ count = 7, turn = 0.5, long = 0.86, wide = 1, out = 0.085, rect = "Petal2", cut = "Tulle" },
				{ count = 9, turn = 0, long = 0.64, wide = 1, out = 0.16, rect = "Petal1", cut = "Tulle" },
			} },
			sleeves = "Long", collar = "Fur", boots = "Fur", sheer = 0.34,
			blouse = { main = Color3.fromRGB(172, 184, 218), trim = Color3.fromRGB(206, 214, 236) },
		},
	},
	-- BRUNHILD'S DEADLIFT DRESS, THE SWAN MAIDEN: white satin with gold feathers in thread, a feather skirt and shoulders from white through coral to gold
	SwanMaiden = {
		look = "SwanMaiden",
		regal = true,
		belt = gownBelt("SwanMaidenParts"),
		ready = true, -- (art/scripts/make_queen_dresses_textures_01.py, ids in default.project.json)
		strength = 0,
		breath = 0,
		breathSeconds = 4.0,
		tint = Color3.fromRGB(255, 255, 255),
		shirt = { main = Color3.fromRGB(214, 204, 194), trim = Color3.fromRGB(214, 158, 70) },
		twoSided = true,
		plain = { Singlet = Color3.fromRGB(214, 204, 194), Belt = Color3.fromRGB(222, 212, 202), Knees = Color3.fromRGB(206, 196, 186), Wrists = Color3.fromRGB(206, 196, 186), Cloth = Color3.fromRGB(214, 204, 194),
			Skirt = Color3.fromRGB(222, 180, 150), Boots = Color3.fromRGB(210, 200, 190) },
		rock = { 0, 1 }, rockStuds = 1, melt = { 0, 1 }, meltStuds = 1, heat = 0, spots = {}, -- (not used by a dress)
		pieces = {},
		gown = {
			look = "SwanMaidenParts",
			rects = GOWN_RECTS, spots = GOWN_SPOTS, edge = { 24 / ROWS, 1000 / ROWS },
			sweet = { share = 0.40, spot = { 72 / ROWS, 1000 / ROWS } },
			skirt = { flare = 0.52, sides = 0.28, long = 0.12, layers = {
				{ count = 16, turn = 0.5, long = 1.0, wide = 0.64, out = 0, rect = "Petal3", cut = "Feather" },
				{ count = 16, turn = 0, long = 0.86, wide = 0.64, out = 0.035, rect = "Petal2", cut = "Feather" },
				{ count = 15, turn = 0.5, long = 0.72, wide = 0.66, out = 0.075, rect = "Petal2", cut = "Feather" },
				{ count = 14, turn = 0, long = 0.54, wide = 0.68, out = 0.115, rect = "Petal1", cut = "Feather" },
				{ count = 13, turn = 0.5, long = 0.36, wide = 0.7, out = 0.15, rect = "Petal1", cut = "Feather" },
			} },
			sleeves = "Feather", collar = "Plain", boots = "Turned",
			blouse = { main = Color3.fromRGB(214, 204, 194), trim = Color3.fromRGB(214, 158, 70) },
		},
	},
	-- Honeycomb (Posy Hexham's Golden Hive set): raised wax walls round deep cells, some full of honey that glows.
	Hive = {
		look = "Hive",
		ready = true, -- (art/ui/hive/hive_colour.png and hive_glow.png, ids in default.project.json)
		strength = 0.8,
		breath = 1.6,
		breathSeconds = 4.2,
		tint = Color3.fromRGB(255, 176, 60),
		plain = { Singlet = Color3.fromRGB(206, 146, 56), Belt = Color3.fromRGB(206, 146, 56), Knees = Color3.fromRGB(206, 146, 56), Wrists = Color3.fromRGB(206, 146, 56), Cloth = Color3.fromRGB(224, 210, 178) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4) },
		pieces = {},
		coat = { Main = { band = "Linen", from = 0.04, to = 0.96, tall = 0.9 }, Lining = { band = "Ribbon", from = 0.04, to = 0.96, tall = 0.9 },
			Rope = { band = "Ribbon", from = 0.3, to = 0.5, tall = 0.16 } },
		bands = { Cell = band(0, 120), Floor = band(128, 248), Linen = band(256, 376), Ribbon = band(384, 504), Wax = band(512, 760), Honey = band(768, 944) },
		laps = {
			Singlet = { band = "Floor", width = 1, height = 0.012, profile = FLAT, bands = 1, start = 0, calm = 0.2, turns = 3,
				cords = { hoop = { band = "Wax", radius = 0.05, edge = 0, foot = 0.06 },
					comb = { wall = "Wax", radius = 0.042, tall = 1.7, cell = 0.44, honeyBand = "Honey", waxBand = "Wax", emptyBand = "Cell", honey = 0.5, wax = 0.5, lid = 0.045 } } },
			Belt = { band = "Floor", width = 1, height = 0.012, profile = FLAT, bands = 1, turns = 3,
				drop = { Stitch = true, Holes = true }, keep = { Lever = true, Bright = true, Badge = true },
				cords = { hoop = { band = "Wax", radius = 0.055, edge = 0.04 },
					comb = { wall = "Wax", radius = 0.05, tall = 1.7, rows = 1, honeyBand = "Honey", waxBand = "Wax", emptyBand = "Cell", honey = 0.75, wax = 0.25, lid = 0.05 } } },
			Knees = { band = "Floor", width = 1, height = 0.012, profile = FLAT, bands = 1, turns = 2,
				cords = { hoop = { band = "Wax", radius = 0.045, edge = 0.05 },
					comb = { wall = "Wax", radius = 0.034, tall = 1.7, cell = 0.34, honeyBand = "Honey", waxBand = "Wax", emptyBand = "Cell", honey = 0.45, wax = 0.55, lid = 0.04 } } },
			Wrists = { band = "Wax", width = 0.17, height = 0.075, profile = COIL, calm = 0.12, turns = 1 },
		},
	},
} :: { [string]: Skin }

-- `skins` (MuscleWear.Want.skins) as they are in `lift`'s mode, nil = the default one: the skins that have modes change.
-- The same table when nothing changes.
function GearSkinConfig.inMode(skins: { [string]: string }?, lift: string?): { [string]: string }?
	if skins == nil or lift == nil then
		return skins
	end
	local out: { [string]: string } = {}
	for kind, name in pairs(skins) do
		local skin = GearSkinConfig.Skins[name]
		local mode = if skin and skin.modes then skin.modes[lift] else nil
		out[kind] = if mode and GearSkinConfig.find(mode) then mode else name
	end
	return out
end

-- Whether any of them changes for a lift.
function GearSkinConfig.hasModes(skins: { [string]: string }?): boolean
	for _, name in pairs(skins or {}) do
		local skin = GearSkinConfig.Skins[name]
		if skin and skin.modes then
			return true
		end
	end
	return false
end

-- The skin with this name once its pictures are uploaded, or nil (the piece is then plain cloth).
function GearSkinConfig.find(name: string?): Skin?
	local skin = if name then GearSkinConfig.Skins[name] else nil
	return if skin and skin.ready then skin else nil
end

return GearSkinConfig
