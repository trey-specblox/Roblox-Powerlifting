--!strict
--[[
	BattlePassConfig
	Shared / Config

	THE BATTLE PASS (GAME_DESIGN §35.3, user 2026-11-28: "a 'battlepass' like system ... like the game fortnite. Where
	there is a free section and premium section"; then "Perhaps the battle pass ui,gui"). A season of `Tiers` levels,
	each `XpPerTier` pass XP; the FREE track has about half the rewards of PREMIUM (user: "the free pass will maby get
	only half the amount of premium"); premium ends on a special reward.

	PLACEHOLDERS: the screen is built first (BattlePassMenu). The season's name, length, XP sources, the premium price
	and the rewards below are NOT decided yet: they are stand-ins from the approved kinds (coins, crates, seasonal
	crates, cook skips, titles; user: "they get more coins, crates, etc, Also for battlepass we can add a few skip cooking
	cooldown passes"). Plate designs wait for the end of development (user 2026-11-28). Nothing here is saved or given.

	A reward: { kind = "Coins", amount } | { kind = "Crate", crate = "Gear" | "Christmas", count } |
	{ kind = "CookSkip", count } | { kind = "Title", name }; `special` = the season's top reward (drawn bigger, shining).
]]

export type Reward = { kind: string, amount: number?, crate: string?, count: number?, name: string?, special: boolean? }
export type Tier = { free: Reward?, premium: Reward }

local BattlePassConfig = {}

BattlePassConfig.Season = {
	number = 1,
	name = "WINTER LIFT", -- placeholder
	days = 30, -- placeholder
}
-- Whether players in live servers see the PASS tab. Off while the pass is a preview: it shows only in Studio.
BattlePassConfig.Live = false
BattlePassConfig.Tiers = 30
BattlePassConfig.XpPerTier = 1000 -- placeholder

local function coins(amount: number): Reward
	return { kind = "Coins", amount = amount }
end
local function crate(kind: string, count: number?): Reward
	return { kind = "Crate", crate = kind, count = count or 1 }
end
local function cookSkip(count: number): Reward
	return { kind = "CookSkip", count = count }
end

-- tier -> its rewards (placeholders). Free on every other tier; premium on every tier.
BattlePassConfig.Track = {} :: { [number]: Tier }
for tier = 1, BattlePassConfig.Tiers do
	local premium: Reward
	if tier == BattlePassConfig.Tiers then
		premium = { kind = "Title", name = "SEASON 1 LEGEND", special = true }
	elseif tier % 10 == 0 then
		premium = crate("Christmas", 3)
	elseif tier % 5 == 0 then
		premium = crate("Christmas", 1)
	elseif tier % 4 == 0 then
		premium = cookSkip(1)
	elseif tier % 3 == 0 then
		premium = crate("Gear", 1)
	else
		premium = coins(2500 * (1 + math.floor(tier / 6)))
	end
	local free: Reward? = nil
	if tier % 2 == 0 then
		if tier % 10 == 0 then
			free = crate("Christmas", 1)
		elseif tier % 6 == 0 then
			free = crate("Gear", 1)
		elseif tier == 14 or tier == 26 then
			free = cookSkip(1)
		else
			free = coins(1500 * (1 + math.floor(tier / 6)))
		end
	end
	BattlePassConfig.Track[tier] = { free = free, premium = premium }
end

--[[
	The pictures (user 2026-11-28: the pass's pictures were "low ... making it seem unclear"): clean Blender renders of the
	game's own models, art/scripts/render_ui_icons_01.py (the premium badge is a real lever belt,
	build_premium_lever_belt_01.py). Uploaded 2026-11-29 (user: "Yes, upload") as images owned by the game's group, from
	art/ui/battlepass (art/ui/battlepass/battle_pass_icons.json keeps the files and their ids).
]]
BattlePassConfig.Icons = {
	Coins = "rbxassetid://95072400785470", -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://103952969197298)
	GearCrate = "rbxassetid://95599503509689", -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://83647025798504)
	ChristmasCrate = "rbxassetid://126198931739652", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://131486833080070)
	CookSkip = "rbxassetid://130315068209236", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://109178020397530)
	FreeBadge = "rbxassetid://124571379709454", -- a red 25 kg plate -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://81133881952750)
	-- (v3 2026-11-29: the whole belt, one strap overlapping itself, the lever on its hole rows, measured from the user's
	-- SBD photos; then all gold for PREMIUM and all red for PREMIUM + 10 LEVELS, like the reference's same-colour emblems)
	PremiumBadge = "rbxassetid://90074925330562", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://93860473456801)
	PremiumPlusBadge = "rbxassetid://85630982641448", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://79741177164896) (the gold belt recoloured red)
}

-- A reward's picture (nil for a title: the screen draws its name card).
function BattlePassConfig.icon(reward: Reward): string?
	local icons = BattlePassConfig.Icons
	if reward.kind == "Coins" then
		return icons.Coins
	elseif reward.kind == "Crate" then
		return if reward.crate == "Christmas" then icons.ChristmasCrate else icons.GearCrate
	elseif reward.kind == "CookSkip" then
		return icons.CookSkip
	end
	return nil
end

-- One line saying what a reward is for (the screen's preview of the picked reward).
function BattlePassConfig.blurb(reward: Reward): string
	if reward.kind == "Coins" then
		return "Coins to spend in the shop and at W Chews."
	elseif reward.kind == "Crate" then
		return if reward.crate == "Christmas" then "A Christmas crate. Only in this season's pass."
			else "Opens for a random piece of CENTRAL gear."
	elseif reward.kind == "CookSkip" then
		return "Skips one cooking wait at W Chews."
	elseif reward.kind == "Title" then
		return "A title over your head and on the Ranks screen."
	end
	return ""
end

-- The words for a reward on its tile ("500 COINS", "CHRISTMAS CRATE x3").
function BattlePassConfig.describe(reward: Reward): string
	if reward.kind == "Coins" then
		local amount = reward.amount or 0
		return (if amount >= 1000 then string.format("%d,%03d", amount // 1000, amount % 1000) else tostring(amount)) .. " COINS"
	elseif reward.kind == "Crate" then
		local name = if reward.crate == "Christmas" then "CHRISTMAS CRATE" else "GEAR CRATE"
		return if (reward.count or 1) > 1 then string.format("%s x%d", name, reward.count or 1) else name
	elseif reward.kind == "CookSkip" then
		return if (reward.count or 1) > 1 then string.format("COOK SKIP x%d", reward.count or 1) else "COOK SKIP"
	elseif reward.kind == "Title" then
		return "TITLE: " .. (reward.name or "")
	end
	return ""
end

return BattlePassConfig
