--!strict
--[[
	EmoteConfig
	Shared / Config

	The emotes (user 2026-11-11: an emote wheel on a key, "8 gym emotes", COLLECTED: every one won is kept and goes on
	the wheel; everyone has the free ones; the rest are won at the celebration NPC's spin, CelebrationConfig.Spin, by
	`rarity`, a duplicate giving the refund back). Made in Blender by art/scripts/emote_animations.py; each its own
	ElevenLabs sound track lined up with it (art/sounds/emote_tracks.json), played in step with the animation on every
	screen. Moving cancels one. Not during a lift, a meet's turn or a mock meet (EmoteService checks).

		id, name     the id (the animation is Emote_<id>) and what players see
		rarity       "Free" (everyone's) or a crate rarity (GearStatsConfig.Rarities' ids)
		animationId  its uploaded animation
		soundtrack   its own sound track; nil until made
		seconds      how long it lasts
		looped       a dance shorter than `seconds`: it goes round until they are over. Its soundtrack is a song: the area's
		             own music steps back for it, and only one plays at a time on each screen
		loudness     of its soundtrack, a share of the others' (songs are recorded louder than sound effects)
		description  what players read on the spin card

	Display and timing only: who may play which is decided on the server (EmoteService, ProfileOperations).
]]

local EmoteConfig = {}

export type Emote = {
	id: string,
	name: string,
	rarity: string,
	animationId: string,
	soundtrack: string?,
	seconds: number,
	looped: boolean?,
	loudness: number?,
	description: string,
}

-- The key that opens the wheel (phones get a button).
EmoteConfig.WheelKey = Enum.KeyCode.B

-- The wheel's order (clockwise from the top).
EmoteConfig.List = {
	{
		id = "Wave", name = "Wave", rarity = "Free", seconds = 2.4,
		animationId = "rbxassetid://96253789869832",
		soundtrack = "rbxassetid://97266615028574",
		description = "A big wave, hand up beside the head.",
	},
	{
		id = "ChalkClap", name = "Chalk Clap", rarity = "Free", seconds = 2.0,
		animationId = "rbxassetid://72056248771419",
		soundtrack = "rbxassetid://88347836224985",
		description = "Two chalky claps at the chest and a rub of the hands.",
	},
	{
		id = "BeltTighten", name = "Belt Tighten", rarity = "Common", seconds = 2.6,
		animationId = "rbxassetid://109479902353538",
		soundtrack = "rbxassetid://129910481363826",
		description = "Hands to the belt, two hard snaps, then a flick of the lever.",
	},
	{
		id = "DoubleBiceps", name = "Double Biceps", rarity = "Common", seconds = 3.0,
		animationId = "rbxassetid://138783964748453",
		soundtrack = "rbxassetid://77190572314131",
		description = "The classic flex, held and shaking.",
	},
	{
		id = "TrapSlap", name = "Trap Slap", rarity = "Uncommon", seconds = 2.6,
		animationId = "rbxassetid://74671777302846",
		soundtrack = "rbxassetid://87589905559182",
		description = "Slaps both traps twice, then a hard clap, chest out. Ready to lift.",
	},
	{
		id = "PointLaugh", name = "Point & Laugh", rarity = "Uncommon", seconds = 3.0,
		animationId = "rbxassetid://90866614477998",
		soundtrack = "rbxassetid://103216270237695",
		description = "Points at someone, then laughs with a hand on the belly.",
	},
	{
		id = "SitBreath", name = "Catch Your Breath", rarity = "Rare", seconds = 5.0,
		animationId = "rbxassetid://72344789838926",
		soundtrack = "rbxassetid://75282229993061",
		description = "Sits down on the floor, forearms on the knees, catching a breath after a big set.",
	},
	{
		id = "MostMuscular", name = "Most Muscular", rarity = "Epic", seconds = 3.2,
		animationId = "rbxassetid://88139141206809",
		soundtrack = "rbxassetid://81047702836611",
		description = "The crab: leans in, fists together, every muscle tensed and shaking.",
	},
	-- Russ Swole's dances (user 2026-12-31, with links: "add them to the emote wheel as well"): emotes from the Roblox catalog,
	-- in order "Pick Up Da Hot Sauce" (138321465711244), "Brazilian Jamal Dancemove" (95206190804018) and "BALENCI WISH NLE"
	-- (101524261038022); animationId is the animation inside each. Danced to the game's own music (art/sounds/music).
	{
		id = "HotSauce", name = "Pick Up Da Hot Sauce", rarity = "Epic", seconds = 9.1, looped = true, loudness = 0.5,
		animationId = "rbxassetid://96666570375935",
		soundtrack = "rbxassetid://87106693918848",
		description = "Russ Swole's hot sauce dance.",
	},
	{
		id = "BrazilianJamal", name = "Brazilian Jamal", rarity = "Epic", seconds = 8.6, looped = true, loudness = 0.5,
		animationId = "rbxassetid://113964692549602",
		soundtrack = "rbxassetid://139456040186146",
		description = "Russ Swole's fast Brazilian footwork.",
	},
	{
		id = "Wish", name = "Balenci Wish", rarity = "Legendary", seconds = 8, looped = true, loudness = 0.5,
		animationId = "rbxassetid://135620249191140",
		soundtrack = "rbxassetid://123613712648806",
		description = "Russ Swole's smoothest dance.",
	},
} :: { Emote }

EmoteConfig.byId = {} :: { [string]: Emote }
for _, emote in ipairs(EmoteConfig.List) do
	EmoteConfig.byId[emote.id] = emote
end

-- Whether everyone has it without winning it.
function EmoteConfig.isFree(id: string): boolean
	local emote = EmoteConfig.byId[id]
	return emote ~= nil and emote.rarity == "Free"
end

-- How loud an emote's sound plays, and how far it carries (studs: full volume near, silent far).
EmoteConfig.Volume = 0.7
EmoteConfig.SoundNear = 14
EmoteConfig.SoundFar = 80

return EmoteConfig
