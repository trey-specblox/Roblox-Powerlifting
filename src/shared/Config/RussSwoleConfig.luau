--!strict
--[[
	RussSwoleConfig
	Shared / Config

	RUSS SWOLE: the man whose spins win walk-outs, celebrations and fails (user 2026-12-30: "He is going to replace Hype Man, hype man
	has no character ... study his looks, his bald head, signature headband, Chain, You can give him that Central USA singlet that we
	have in the photo ... Make him just be dancing, i do have permission for this"). Modelled, stylised, on the powerlifter Russel
	Orhii with his permission: bald, a wide black headband, a big smile and a short goatee, a thick silver chain, the blue and red
	striped USA singlet over a navy tee, no belt; a lean, very muscular 93 kg lifter.

	Server Economy/RussSwole builds him where CelebrationConfig.Spin's spot is. Only things the game already has: its muscle body and
	fitted clothes, the Gym Owner's headband model in black, a beard from the Roblox catalog, Roblox's own emotes.
]]
local rgb = Color3.fromRGB
local BLACK, NAVY, RED = rgb(20, 20, 23), rgb(20, 30, 76), rgb(214, 16, 40)

local RussSwoleConfig = {}

-- (deep brown, user 2026-12-31: "a little darker"; less red than before, as the gym's warm light turned (116, 74, 48) orange)
RussSwoleConfig.Skin = rgb(66, 44, 34)
RussSwoleConfig.Body = { classKg = 93, level = 0.95 }
RussSwoleConfig.Looks = {
	-- (a short goatee: "Goatee Chin Beard" by Jazzyx3; the wide white grin the Gym Owner's face picture has too)
	onFace = "6276625758", face = "rbxassetid://90036854930002",
	-- (user 2026-12-31: "just use a Roblox chain accessory, just get a big silver chain": "Iced Out Chain" by genkroco)
	onNeck = "5270699726",
	fit = {
		["6275961551"] = { move = Vector3.new(0, -0.01, 0.05), size = Vector3.new(1, 0.9, 1), tilt = 7 },
		["5230584227"] = { move = Vector3.new(0, 0.13, 0.05), size = Vector3.new(1.42, 1.3, 1.46), tilt = 5 },
	},
}
RussSwoleConfig.Wears = {
	cut = "singlet", main = rgb(8, 78, 158), panel = RED, piping = RED,
	-- (user 2026-12-31: "make the singlet a one on one copy" of the one in their photo: art/scripts/make_russ_singlet.py draws it,
	--  with CENTRAL in the maker's box)
	print = { mode = "wrap", image = "rbxassetid://96157888830838", front = { 0, 688 / 1024 }, back = { 696 / 1024, 1008 / 1024 }, plain = { 1016 / 1024, 0.5 } },
	top = { style = "Tee", main = NAVY, trim = RED },
	shoes = { Upper = NAVY, Trim = RED, Sole = rgb(236, 234, 228) },
}
-- The Gym Owner's headband model (CoachLookConfig) in black, without its patch: `tall` times as wide a band, `down` (share of the
-- head's height) lower, over the forehead, `round` of its width: it sits on bare skin.
RussSwoleConfig.Headband = { assetId = 111824839445598, fittedHeadScale = 1.21, colours = {
	Band = BLACK, Knot = BLACK, Tails = BLACK,
}, tall = 1.7, down = 0.1, round = 0.845 }
-- His show (user 2026-12-31: "dont make him do basic emotes, make him do like cool emotes like breakdancing or just extravagant
-- emotes"): the three the user picked (EmoteConfig: players can win them from him) between Roblox's own, one going over into the
-- next. `times` each.
RussSwoleConfig.Dances = {
	{ name = "Pick Up Da Hot Sauce", id = 96666570375935, times = 1 },
	{ name = "Top Rock", id = 10714336041, times = 1 },
	{ name = "Break Dance", id = 10714003221, times = 3 },
	{ name = "Brazilian Jamal", id = 113964692549602, times = 3 },
	{ name = "Backflip", id = 13694100677, times = 2 },
	{ name = "Olympic Dismount", id = 18665825805, times = 1 },
	{ name = "Balenci Wish", id = 135620249191140, times = 2 },
	{ name = "Godlike", id = 10714347256, times = 1 },
}

return RussSwoleConfig
