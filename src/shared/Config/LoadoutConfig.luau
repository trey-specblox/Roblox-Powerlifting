--!strict
--[[
	LoadoutConfig
	Shared / Config

	Collections and attempt slots (user 2026-11-12: "I want people to be able to collect these walk outs, celebrations,
	and lift fails ... Give the user 3 slots ... 1st attempt celebration, 2nd attempt celebration 3rd attempt. Do the same
	for walk outs"). This replaces the earlier reroll (one at a time, each spin replacing it).

		collected   every walk-out, celebration and fail style won at Hype Man is kept (a duplicate gives coins back,
		            CelebrationConfig.Spin.duplicateRefund). Everyone has each kind's Default.
		slots       three per kind: what they do on their 1st, 2nd and 3rd attempt, at every lift (squat, bench and
		            deadlift alike). Any slot can hold any one they own; the same one can sit in several.
		pages       the emote wheel (client EmoteWheel, key B) has a page per kind, switched with its arrows: EMOTES,
		            WALK-OUTS, CELEBRATIONS, FAILS. The three slot pages are where they swap what is in each slot.

	The server decides everything (ProfileOperations.setLoadoutSlot checks they own it); this only names things.
]]

local ConfigFolder = script.Parent
local CelebrationConfig = require(ConfigFolder:WaitForChild("CelebrationConfig"))
local EntranceConfig = require(ConfigFolder:WaitForChild("EntranceConfig"))
local GymPeopleConfig = require(ConfigFolder:WaitForChild("GymPeopleConfig"))
local GymQuestConfig = require(ConfigFolder:WaitForChild("GymQuestConfig"))
local StationAnimationConfig = require(ConfigFolder:WaitForChild("StationAnimationConfig"))

local LoadoutConfig = {}

-- One slot per attempt.
LoadoutConfig.Slots = 3

-- The kinds with slots, in the wheel's page order (after EMOTES).
LoadoutConfig.Kinds = { "Entrance", "Celebration", "Fail" }

-- Every page of the wheel, in order, and what each is called on screen.
LoadoutConfig.Pages = { "Emote", "Entrance", "Celebration", "Fail" }
LoadoutConfig.Titles = {
	Emote = "EMOTES",
	Entrance = "WALK-OUTS",
	Celebration = "CELEBRATIONS",
	Fail = "FAILS",
} :: { [string]: string }

-- What each slot is called.
LoadoutConfig.SlotNames = { "1ST ATTEMPT", "2ND ATTEMPT", "3RD ATTEMPT" }

-- When each kind happens, for the wheel's hub.
LoadoutConfig.When = {
	Entrance = "Your walk out to the bar, then its hype move",
	Celebration = "After a good lift",
	Fail = "When you miss a lift",
} :: { [string]: string }

local KIND_SET = { Entrance = true, Celebration = true, Fail = true }

function LoadoutConfig.isKind(kind: any): boolean
	return typeof(kind) == "string" and KIND_SET[kind] == true
end

-- Everyone's free one of a kind.
function LoadoutConfig.defaultOf(kind: string): string
	if kind == "Entrance" then
		return EntranceConfig.DefaultId
	elseif kind == "Fail" then
		return "Default"
	end
	return CelebrationConfig.Default
end

-- True for any id of that kind the game has (its Default included).
function LoadoutConfig.isItem(kind: string, id: any): boolean
	if typeof(id) ~= "string" then
		return false
	end
	if kind == "Entrance" then
		return EntranceConfig.get(id) ~= nil
	elseif kind == "Fail" then
		return StationAnimationConfig.failStyle(id) ~= nil
	elseif kind == "Celebration" then
		return CelebrationConfig.byId[id] ~= nil
	end
	return false
end

export type Item = { id: string, name: string, rarity: string, description: string }

-- A still of a character's own move (their scenes are code, which a menu's little figure can't play), or nil.
function LoadoutConfig.pictureOf(kind: string, id: string): string?
	if kind == "Entrance" then
		local entrance = EntranceConfig.get(id)
		return if entrance then entrance.picture else nil
	elseif kind == "Fail" then
		local style = StationAnimationConfig.SetFails[id]
		return if style then style.picture else nil
	end
	local celebration = CelebrationConfig.byId[id]
	return if celebration then celebration.picture else nil
end

-- Everything of a kind, Default first then by rarity (each config's own order within a rarity).
function LoadoutConfig.items(kind: string): { Item }
	local all: { Item } = {}
	if kind == "Entrance" then
		for _, id in ipairs(EntranceConfig.Order) do
			local entrance = EntranceConfig.Entrances[id]
			table.insert(all, { id = id, name = entrance.name, rarity = entrance.rarity, description = entrance.description })
		end
		for _, id in ipairs(EntranceConfig.SetOrder) do
			local entrance = EntranceConfig.Entrances[id]
			table.insert(all, { id = id, name = entrance.name, rarity = entrance.rarity, description = entrance.description })
		end
	elseif kind == "Fail" then
		for _, id in ipairs(StationAnimationConfig.FailStyleOrder) do
			local style: any = if id == "Default" then StationAnimationConfig.DefaultFailStyle else StationAnimationConfig.FailStyles[id]
			if style then
				table.insert(all, { id = id, name = style.name, rarity = style.rarity, description = style.description })
			end
		end
		for _, id in ipairs(StationAnimationConfig.SetFailOrder) do
			local style = StationAnimationConfig.SetFails[id]
			table.insert(all, { id = id, name = style.name, rarity = style.rarity, description = style.description })
		end
	elseif kind == "Celebration" then
		for _, celebration in ipairs(CelebrationConfig.List) do
			table.insert(all, {
				id = celebration.id, name = celebration.name, rarity = celebration.rarity, description = celebration.description,
			})
		end
		for _, celebration in ipairs(CelebrationConfig.SetList) do
			table.insert(all, {
				id = celebration.id, name = celebration.name, rarity = celebration.rarity, description = celebration.description,
			})
		end
	end
	local rank: { [string]: number } = {}
	for index, rarity in ipairs(CelebrationConfig.RarityOrder) do
		rank[rarity] = index
	end
	local position: { [Item]: number } = {}
	for index, item in ipairs(all) do
		position[item] = index
	end
	table.sort(all, function(a, b)
		local ra, rb = rank[a.rarity] or 99, rank[b.rarity] or 99
		if ra ~= rb then
			return ra < rb
		end
		return position[a] < position[b]
	end)
	return all
end

--[[
	What a spin at Hype Man can land on. The characters' own moves (GymQuestConfig.Lines' `rolls`, user 2026-12-24:
	"everything should be rollable") are in it, marked `from`; a character who is not in the gym (GymPeopleConfig `away`)
	has theirs left out. The server's roll and the spin card both read this list, so they can't disagree.

	LEGENDARY is only the characters' moves (user 2026-12-24: "legendaries will be the stuff that can give you a part of a
	quest"). One is never won twice: once a player owns every one there is, a Legendary roll lands on the next rarity
	down (spinHas, which the card's odds read too).
]]
export type SpinItem = { id: string, name: string, rarity: string, description: string, from: string?, picture: string? }

local setMoves: { [string]: { [string]: { from: string, picture: string? } } } = { Entrance = {}, Celebration = {}, Fail = {} }
for _, person in ipairs(GymPeopleConfig.People) do
	local line = GymQuestConfig.Lines[person.id]
	if line and not person.away then
		for _, move in ipairs(line.rolls) do
			setMoves[move.kind][move.id] = { from = person.id, picture = LoadoutConfig.pictureOf(move.kind, move.id) }
		end
	end
end

-- The moves of a character who is out of the game for now (GymPeopleConfig `away`, user 2026-12-28): nobody can win them, so
-- the menus show them only to a player who owns them already.
local awayMoves: { [string]: { [string]: boolean } } = { Entrance = {}, Celebration = {}, Fail = {} }
for _, person in ipairs(GymPeopleConfig.People) do
	local line = GymQuestConfig.Lines[person.id]
	if line and person.away then
		for _, move in ipairs(line.rolls) do
			awayMoves[move.kind][move.id] = true
		end
	end
end

function LoadoutConfig.isAway(kind: string, id: string): boolean
	return awayMoves[kind] ~= nil and awayMoves[kind][id] == true
end

local spinPools: { [string]: { SpinItem } } = {}
function LoadoutConfig.spinPool(kind: string): { SpinItem }
	local known = spinPools[kind]
	if known then
		return known
	end
	local usual: { [string]: boolean } = {}
	if kind == "Entrance" then
		for _, id in ipairs(EntranceConfig.Order) do
			usual[id] = true
		end
	elseif kind == "Fail" then
		for _, id in ipairs(StationAnimationConfig.FailStyleOrder) do
			usual[id] = true
		end
	else
		for _, celebration in ipairs(CelebrationConfig.List) do
			usual[celebration.id] = true
		end
	end
	local out: { SpinItem } = {}
	for _, item in ipairs(LoadoutConfig.items(kind)) do
		local own = setMoves[kind] and setMoves[kind][item.id]
		if item.rarity ~= "Default" and (own or usual[item.id]) then
			table.insert(out, { id = item.id, name = item.name, rarity = item.rarity, description = item.description,
				from = if own then own.from else nil, picture = if own then own.picture else nil })
		end
	end
	spinPools[kind] = out
	return out
end

-- The rarities a spin of `kind` can still land on: a character's move they own no longer counts.
function LoadoutConfig.spinHas(kind: string, owns: (string) -> boolean): { [string]: boolean }
	local has = {}
	for _, item in ipairs(LoadoutConfig.spinPool(kind)) do
		if item.from == nil or not owns(item.id) then
			has[item.rarity] = true
		end
	end
	return has
end

-- How many more spins of `kind` until a Legendary is certain (1 = the next one), from the spins since the last (`count`).
-- Nil when there is none left to win.
function LoadoutConfig.sureIn(kind: string, count: number?, owns: (string) -> boolean): number?
	if not LoadoutConfig.isKind(kind) or not LoadoutConfig.spinHas(kind, owns).Legendary then
		return nil
	end
	local most = CelebrationConfig.Spin.sureWithin
	local since = if typeof(count) == "number" and count == count then math.clamp(math.floor(count), 0, most - 1) else 0
	return most - since
end

-- What a spin of `kind` that landed on `rarity` may give, each as likely: the characters' moves not owned yet, else the
-- usual ones.
function LoadoutConfig.spinMay(kind: string, rarity: string, owns: (string) -> boolean): { string }
	local usual, set = {}, {}
	for _, item in ipairs(LoadoutConfig.spinPool(kind)) do
		if item.rarity == rarity then
			if item.from == nil then
				table.insert(usual, item.id)
			elseif not owns(item.id) then
				table.insert(set, item.id)
			end
		end
	end
	return if #set > 0 then set else usual
end

-- One of a kind's things of `rarity`, or nil when it has none. `owns` says what the player has; `next` gives 0 to 1.
function LoadoutConfig.spinPick(kind: string, rarity: string, owns: (string) -> boolean, next: () -> number): string?
	local from = LoadoutConfig.spinMay(kind, rarity, owns)
	return if #from > 0 then from[math.min(#from, 1 + math.floor(next() * #from))] else nil
end

-- The slot used on an attempt (1, 2, 3; anything else is the nearest).
function LoadoutConfig.slotFor(attempt: number?): number
	if typeof(attempt) ~= "number" or attempt ~= attempt then
		return 1
	end
	return math.clamp(math.floor(attempt), 1, LoadoutConfig.Slots)
end

return LoadoutConfig
