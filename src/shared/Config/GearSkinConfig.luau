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
}

-- On every skinned part (its look is a SurfaceAppearance of this name inside it).
GearSkinConfig.Tag = "GearSkin"
-- (the skin's name, on the same part)
GearSkinConfig.SkinAttribute = "SkinName"
GearSkinConfig.AppearanceName = "GearSkinLook"
GearSkinConfig.LooksFolder = "GearLooks"

local ROWS = 1024
local function spot(i: number): { number }
	return { (i - 0.5) / 8, 1014 / ROWS }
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

GearSkinConfig.Skins = {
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
	-- plain black lever belt.
	KingArmour = {
		look = "KingArmour",
		ready = true, -- (art/ui/wukong/king_colour.png, _metal, _rough, _glow, ids in default.project.json)
		strength = 0.5,
		breath = 1.2,
		breathSeconds = 3.4,
		tint = Color3.fromRGB(120, 255, 190),
		plain = { Singlet = Color3.fromRGB(206, 140, 36), Belt = Color3.fromRGB(22, 22, 23), Knees = Color3.fromRGB(206, 140, 36), Wrists = Color3.fromRGB(206, 140, 36), Cloth = Color3.fromRGB(168, 12, 20) },
		rock = { 0, 248 / ROWS },
		rockStuds = 4,
		melt = { 0, 248 / ROWS },
		meltStuds = 4,
		heat = 976 / ROWS,
		spots = { Lever = spot(1), Bright = spot(2), Badge = spot(3), Holes = spot(4), Outer = spot(5), Lining = spot(8), Stitch = spot(6) },
		pieces = {
			Belt = { spacing = 0.5, height = { 0.01, 0.01 }, gap = { 0.02, 0.02 }, bare = { 1, 1 }, lumps = 0, drips = 0,
				dripLength = { 0, 0 }, crust = {}, keep = { Outer = true, Lining = true, Stitch = true, Holes = true, Lever = true, Bright = true, Badge = true }, turns = 1 },
		},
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

-- The skin with this name once its pictures are uploaded, or nil (the piece is then plain cloth).
function GearSkinConfig.find(name: string?): Skin?
	local skin = if name then GearSkinConfig.Skins[name] else nil
	return if skin and skin.ready then skin else nil
end

return GearSkinConfig
