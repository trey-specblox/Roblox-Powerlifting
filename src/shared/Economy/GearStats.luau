--!strict
--[[
	GearStats
	Shared / Economy

	The sums for gear with stats (GAME_DESIGN.md §35.12), from GearStatsConfig. Pure:
	it decides nothing about who owns what and never writes a save. The server's
	answer is the one that counts; the client uses the same sums to draw the menus.

		crate            a crate by its id
		roll             what a crate gives
		techniqueBonus / trainingSpeed    what worn pieces add on one lift
		producer         the lift's modifier source (ModifierRegistry): gear's technique
		                 on EffectiveTechnique, so a lift is easier to perform. There is
		                 no channel for Competition Number, so gear can never raise it.

	PERFORMANCE: a few table lookups, once when a lift starts or a training tick runs.
]]

local Shared = script.Parent.Parent
local ConfigFolder = Shared:WaitForChild("Config")
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local LuckConfig = require(ConfigFolder:WaitForChild("LuckConfig"))
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local WornGearConfig = require(ConfigFolder:WaitForChild("WornGearConfig"))
local ModifiersFolder = Shared:WaitForChild("Modifiers")
local ModifierChannel = require(ModifiersFolder:WaitForChild("ModifierChannel"))
local ModifierSet = require(ModifiersFolder:WaitForChild("ModifierSet"))

local GearStats = {}

GearStats.SourceName = "GearStats"

-- One piece of stat gear, as saved. Its stats are read from its rarity, so they can be rebalanced.
export type Piece = {
	slot: string,
	rarity: string,
	-- The ShopConfig item whose look it has.
	look: string,
}

-- The rare suit with this id, or nil. Safe with anything a client sends.
function GearStats.suit(id: any): GearStatsConfig.Suit?
	for _, suit in ipairs(GearStatsConfig.Suits) do
		if suit.id == id then
			return suit
		end
	end
	return nil
end

function GearStats.rarity(id: any): GearStatsConfig.Rarity?
	for _, rarity in ipairs(GearStatsConfig.Rarities) do
		if rarity.id == id then
			return rarity
		end
	end
	return GearStats.suit(id)
end

-- A rarity's place from the bottom (1 = Common), the rare suits above them all; 0 for an unknown one.
function GearStats.rank(id: any): number
	for index, rarity in ipairs(GearStatsConfig.Rarities) do
		if rarity.id == id then
			return index
		end
	end
	return if GearStats.suit(id) then #GearStatsConfig.Rarities + 1 else 0
end

-- Whether a piece of this rarity in this slot helps this lift.
local function helps(slot: string, rarity: GearStatsConfig.Rarity, lift: string): boolean
	if rarity.onlyLift then
		return rarity.onlyLift == lift
	end
	local lifts = GearStatsConfig.SlotLifts[slot]
	return lifts ~= nil and lifts[lift] == true
end

-- What a piece of this rarity and look gives: its rarity's numbers, or a character's own gear's (GearStatsConfig.QuestGear).
local function numbersOf(rarity: GearStatsConfig.Rarity, look: string?): { technique: number, trainingSpeed: number }
	local set = if look and rarity.id == "Legendary" then GearStats.setOf(look) else nil
	return if set and set.questGear then GearStatsConfig.QuestGear else rarity
end

-- The look a saved piece shows: its own, or what stands in for one taken out of the game (GearStatsConfig.RetiredLooks).
function GearStats.shownLook(look: any): any
	return if typeof(look) == "string" then GearStatsConfig.RetiredLooks[look] or look else look
end

-- The crate with this id, or nil. Safe with anything a client sends.
function GearStats.crate(id: any): GearStatsConfig.Crate?
	id = if typeof(id) == "string" then GearStatsConfig.RetiredCrates[id] or id else id
	for _, crate in ipairs(GearStatsConfig.Crates) do
		if crate.id == id then
			return crate
		end
	end
	return nil
end

-- The looks this crate's item can come out with at this rarity (ShopConfig `onlyRarity`: every look has one; one without
-- would come out at any rarity that has none of its own). Each is as likely as the others.
function GearStats.crateLooks(crate: GearStatsConfig.Crate, rarity: string): { string }
	local category: string? = crate.category
	if category == nil then
		for _, slot in ipairs(WornGearConfig.Slots) do
			if slot.id == crate.slot then
				category = slot.category
			end
		end
	end
	local own: { string } = {}
	local looks: { string } = {}
	for _, item in ipairs(ShopConfig.Items) do
		-- (a reward-only look, the TTT singlet, never comes out of a crate)
		if item.category == category and not item.rewardOnly then
			if item.onlyRarity == rarity then
				table.insert(own, item.id)
			elseif item.onlyRarity == nil then
				table.insert(looks, item.id)
			end
		end
	end
	return if #own > 0 then own else looks
end

-- What this crate gives: its rarity by the odds (with the opener's `luck` applied, LuckConfig.rarityOdds: the server
-- passes the player's; 1 or nil = the plain odds), with one of its item's looks. `forced` = this rarity whatever the odds
-- (the admin panel and Studio tests).
function GearStats.roll(random: Random, crate: GearStatsConfig.Crate, luck: number?, forced: string?): Piece
	local pick = random:NextNumber()
	local rarity = GearStatsConfig.Rarities[1].id
	local odds = LuckConfig.rarityOdds(GearStatsConfig.Rarities, luck or 1)
	local upTo = 0
	for index, entry in ipairs(GearStatsConfig.Rarities) do
		upTo += odds[index]
		if pick < upTo then
			rarity = entry.id
			break
		end
	end
	if forced and GearStats.rarity(forced) then
		rarity = forced
	end
	local from = GearStats.crateLooks(crate, rarity)
	return { slot = crate.slot, rarity = rarity, look = from[random:NextInteger(1, #from)] }
end

-- One piece of this rarity from ALL the coin crates together, every look as likely as the others (a season crate's ordinary
-- gear: a crate picked first would make a belt's Epics rarer than the rest, belts have two).
function GearStats.rollAny(random: Random, rarity: string): Piece
	local all: { Piece } = {}
	for _, crate in ipairs(GearStatsConfig.Crates) do
		for _, look in ipairs(GearStats.crateLooks(crate, rarity)) do
			table.insert(all, { slot = crate.slot, rarity = rarity, look = look })
		end
	end
	return all[random:NextInteger(1, #all)]
end

-- Whether a saved inventory has passed the coach's test for this suit (GAME_DESIGN §35.12).
function GearStats.suitPassed(inventory: any, suitId: string): boolean
	local tests = if typeof(inventory) == "table" then inventory.suitTests else nil
	local test = if typeof(tests) == "table" then tests[suitId] else nil
	return typeof(test) == "table" and test.passed == true
end

--[[
	The three test weights for a Competition Number: its shares, rounded down to the weight step, so a test is never over the
	approved shares (user 2026-11-06). On a small Competition Number two can be the same: 25 gives 25, 25, 27.5.
]]
function GearStats.suitTestWeights(competitionNumber: number, stepKg: number): { number }
	local weights: { number } = {}
	for _, share in ipairs(GearStatsConfig.SuitTest.Shares) do
		-- The tiny extra keeps 1.05 x 100, a hair under 105 in a computer's sums, from rounding down a whole step.
		table.insert(weights, math.max(math.floor(competitionNumber * share / stepKg + 1e-6) * stepKg, stepKg))
	end
	return weights
end

-- "23h 59m", or "0:20" under an hour.
function GearStats.waitText(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	if whole >= 3600 then
		return string.format("%dh %02dm", whole // 3600, (whole % 3600) // 60)
	end
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- slot -> rarity for what a saved inventory has on. Bad entries count for nothing, nor does a suit still locked.
function GearStats.wornRarities(inventory: any): { [string]: string }
	local worn: { [string]: string } = {}
	local wearing = if typeof(inventory) == "table" then inventory.wearingPieces else nil
	local pieces = if typeof(inventory) == "table" then inventory.pieces else nil
	if typeof(wearing) ~= "table" or typeof(pieces) ~= "table" then
		return worn
	end
	for slot, pieceId in pairs(wearing) do
		local piece = pieces[pieceId]
		if typeof(piece) == "table" and piece.slot == slot and GearStats.rarity(piece.rarity) then
			local trial = inventory.suitTrial
			local inTest = typeof(trial) == "table" and trial.pieceId == pieceId
			if GearStats.suit(piece.rarity) == nil or inTest or GearStats.suitPassed(inventory, piece.rarity) then
				worn[slot] = piece.rarity
			end
		end
	end
	return worn
end

-- What pieces of these rarities (slot -> rarity) and `looks` (slot -> look) add to effective technique on `lift`.
function GearStats.techniqueBonus(worn: { [string]: string }, lift: string, looks: { [string]: string }): number
	local total = 0
	for slot, rarityId in pairs(worn) do
		local rarity = GearStats.rarity(rarityId)
		if rarity and helps(slot, rarity, lift) then
			total += numbersOf(rarity, looks[slot]).technique
		end
	end
	return total
end

-- slot -> look (ShopConfig id) for the same worn pieces as wornRarities.
function GearStats.wornLooks(inventory: any): { [string]: string }
	local looks: { [string]: string } = {}
	for slot in pairs(GearStats.wornRarities(inventory)) do
		local look = GearStats.shownLook(inventory.pieces[inventory.wearingPieces[slot]].look)
		if typeof(look) == "string" then
			looks[slot] = look
		end
	end
	return looks
end

-- How many of a set's slots these looks (slot -> ShopConfig id) fill.
function GearStats.setCount(set: GearStatsConfig.Set, looks: { [string]: string }): number
	local count = 0
	for _, slot in ipairs(set.slots) do
		local item = if looks[slot] then ShopConfig.find(looks[slot]) else nil
		if item and item.set == set.id then
			count += 1
		end
	end
	return count
end

-- The set worn in full, or nil.
function GearStats.fullSet(looks: { [string]: string }): GearStatsConfig.Set?
	for _, set in ipairs(GearStatsConfig.Sets) do
		if GearStats.setCount(set, looks) == #set.slots then
			return set
		end
	end
	return nil
end

-- The set a look belongs to, or nil.
function GearStats.setOf(look: string): GearStatsConfig.Set?
	local item = ShopConfig.find(look)
	for _, set in ipairs(GearStatsConfig.Sets) do
		if item and item.set == set.id then
			return set
		end
	end
	return nil
end

-- A look's own small boost (an accessory, ShopConfig `boost`), or nil.
local function boostOf(look: string?): { text: string, technique: number?, lift: string?, jobGains: number? }?
	local item = if look then ShopConfig.find(look) else nil
	return if item then item.boost else nil
end

-- What the worn accessory adds to effective technique on `lift`, from these looks (slot -> ShopConfig id).
function GearStats.accessoryTechnique(looks: { [string]: string }, lift: string): number
	local boost = boostOf(looks.Accessory)
	return if boost and boost.technique and (boost.lift == nil or boost.lift == lift) then boost.technique else 0
end

-- What the worn accessory adds to the stats the gym people's jobs give (0.03 = 3% more; coins until 2026-12-30: jobs pay none now).
function GearStats.jobGains(inventory: any): number
	local boost = boostOf(GearStats.wornLooks(inventory).Accessory)
	return if boost and boost.jobGains then boost.jobGains else 0
end

-- Whether a piece may be scrapped: not one that is earned only once (ShopConfig `keep`).
function GearStats.canScrap(piece: Piece): boolean
	local item = ShopConfig.find(piece.look)
	return not (item ~= nil and item.keep == true)
end

-- Everything a saved inventory's worn gear adds to effective technique on `lift`: its pieces, a full set's bonus and the
-- worn accessory's own boost.
function GearStats.wornTechnique(inventory: any, lift: string): number
	local looks = GearStats.wornLooks(inventory)
	local set = GearStats.fullSet(looks)
	return GearStats.techniqueBonus(GearStats.wornRarities(inventory), lift, looks) + (if set then set.technique else 0)
		+ GearStats.accessoryTechnique(looks, lift)
end

-- What they add to technique training speed on `lift` (0.1 = +10%), up to the cap.
function GearStats.trainingSpeed(worn: { [string]: string }, lift: string, looks: { [string]: string }): number
	local total = 0
	for slot, rarityId in pairs(worn) do
		local rarity = GearStats.rarity(rarityId)
		if rarity and helps(slot, rarity, lift) then
			total += numbersOf(rarity, looks[slot]).trainingSpeed
		end
	end
	return math.min(total, GearStatsConfig.MaxTrainingSpeed)
end

-- "RARE GOLD STANDARD BELT", or a rare suit's own name.
function GearStats.pieceName(piece: Piece): string
	local suit = GearStats.suit(piece.rarity)
	if suit then
		return suit.name
	end
	local item = ShopConfig.find(piece.look)
	return string.upper(piece.rarity .. " " .. (if item then item.name else "gear"))
end

-- A technique amount as screens show it: 1.5 -> "15" (GearStatsConfig.ShownPerPoint).
function GearStats.shown(technique: number): string
	return string.format("%d", math.floor(technique * GearStatsConfig.ShownPerPoint + 0.5))
end

-- "+20 TECHNIQUE  ·  +5% TRAINING".
function GearStats.statText(rarityId: string, look: string?): string
	local rarity = GearStats.rarity(rarityId)
	if rarity == nil then
		return ""
	end
	if rarity.onlyLift then
		return string.format("+%s TECHNIQUE ON %s", GearStats.shown(rarity.technique), string.upper(rarity.onlyLift))
	end
	local gives = numbersOf(rarity, look)
	return string.format("+%s TECHNIQUE  ·  +%d%% TRAINING", GearStats.shown(gives.technique), math.floor(gives.trainingSpeed * 100 + 0.5))
end

-- "SQUAT AND BENCH": which lifts a slot's pieces help.
function GearStats.liftsText(slot: string): string
	local helps = GearStatsConfig.SlotLifts[slot] or {}
	local names = {}
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		if helps[lift] then
			table.insert(names, string.upper(lift))
		end
	end
	if #names == 3 then
		return "ALL THREE LIFTS"
	end
	return table.concat(names, " AND ")
end

-- What a piece gives, in two lines: the numbers, and what they are for (an accessory's own boost; an outfit is looks only).
function GearStats.pieceText(piece: Piece): (string, string)
	if piece.slot == "Accessory" then
		local boost = boostOf(piece.look)
		return if boost then boost.text else "Looks only.", "One accessory counts at a time."
	elseif piece.slot == "Outfit" then
		return "Looks only.", "It goes out of sight by itself while you lift."
	end
	return GearStats.statText(piece.rarity, piece.look), "MAKES " .. GearStats.liftsText(piece.slot) .. " EASIER"
end

-- The lift's modifier source (ModifierRegistry.register): the worn pieces' technique, on every lift the player makes.
function GearStats.producer(context: any): ModifierSet.ModifierSet
	local set = ModifierSet.create()
	local profile = context.profile
	local lift = context.liftName
	if typeof(profile) ~= "table" or typeof(lift) ~= "string" then
		return set
	end
	local bonus = GearStats.wornTechnique(profile.inventory, lift)
	if bonus > 0 then
		ModifierSet.add(set, { channel = ModifierChannel.EffectiveTechnique, operation = "Add", value = bonus, source = GearStats.SourceName })
	end
	return set
end

return GearStats
