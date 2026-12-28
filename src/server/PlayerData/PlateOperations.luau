--!strict
--[[
	PlateOperations
	Server / PlayerData

	The plate designs and bar skins on one save (`plates`, PlateDesignConfig, GAME_DESIGN §35.2): owning one, wearing one,
	taking it off, and opening the season crates they come in.

	SAVED FIELDS (server-written): `owned` design id -> when it was given (Unix seconds), `worn` the plates' id worn or "",
	`bar` the bar skin's or "" (missing on a save from before the bars: read as ""). A season crate's own gear is noted in
	`owned` too, so a second one is known; the piece itself is in the inventory with the rest of the gear.

	SECURITY BOUNDARY: grant is called by the server's own rewards only. A client can ask to wear a design; it must own it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local PlayerProfileSchema = require(script.Parent:WaitForChild("PlayerProfileSchema"))
local ProfileOperations = require(script.Parent:WaitForChild("ProfileOperations"))

type ProfileData = PlayerProfileSchema.ProfileData

local PlateOperations = {}

export type View = { owned: { [string]: boolean }, worn: string, bar: string }

local function usable(data: ProfileData): any?
	local plates = (data :: any).plates
	if typeof(plates) ~= "table" or typeof(plates.owned) ~= "table" or typeof(plates.worn) ~= "string" then
		return nil
	end
	return plates
end

-- What the player owns and wears. A design no longer in the game is left out (its save entry stays).
function PlateOperations.view(data: ProfileData): View
	local plates = usable(data)
	local view: View = { owned = {}, worn = "", bar = "" }
	if plates == nil then
		return view
	end
	for id in pairs(plates.owned) do
		if PlateDesignConfig.find(id) then
			view.owned[id] = true
		end
	end
	if view.owned[plates.worn] then
		view.worn = plates.worn
	end
	if typeof(plates.bar) == "string" and view.owned[plates.bar] then
		view.bar = plates.bar
	end
	return view
end

-- Gives plates or a bar. True when they have it now, already owned included. SERVER-ONLY.
function PlateOperations.grant(data: ProfileData, id: string, nowUnix: number): boolean
	local plates = usable(data)
	local design = PlateDesignConfig.find(id)
	if plates == nil or design == nil or design.kind == "Gear" or not PlateDesignConfig.ready(id) or nowUnix ~= nowUnix or nowUnix < 0 then
		return false
	end
	if plates.owned[id] == nil then
		plates.owned[id] = math.floor(nowUnix)
	end
	return true
end

-- `pieceId`: the inventory id of a gear prize, and `piece` the piece. `coins`: what plates or a bar they already had paid.
-- `again`: one of the crate's own things they have had before.
export type Prize = { design: string?, again: boolean?, coins: number?, pieceId: string?, piece: any? }

local function piecesHeld(data: ProfileData): number
	local inventory, n = (data :: any).inventory, 0
	if typeof(inventory) == "table" and typeof(inventory.pieces) == "table" then
		for _ in pairs(inventory.pieces) do
			n += 1
		end
	end
	return n
end

--[[
	Opens one season crate (inventory item `itemId`, PlateDesignConfig.Crates): one of its own things or ordinary gear, by its
	chances. `pick` is the server's own roll, 0 to 1; `ordinary(rarity)` makes the ordinary piece. The crate is used up and
	the prize given together, or nothing is written and nil comes back ("Full": there is no room for a piece; asked before
	the roll, so the answer says nothing about what would have come). SERVER-ONLY.
]]
function PlateOperations.openCrate(data: ProfileData, itemId: string, nowUnix: number, pick: number, ordinary: (rarity: string) -> any)
	: (Prize?, PlateDesignConfig.Crate?, "Full"?)
	local plates = usable(data)
	local crate = PlateDesignConfig.crate(ProfileOperations.crateOfItem(data, itemId))
	if plates == nil or crate == nil or nowUnix ~= nowUnix or nowUnix < 0 or pick ~= pick then
		return nil, nil
	end
	if piecesHeld(data) >= GearStatsConfig.MaxPieces then
		return nil, nil, "Full"
	end
	local design, rarity = PlateDesignConfig.roll(crate, pick)
	local prize: Prize
	if design and design.gear == nil and plates.owned[design.id] ~= nil then
		if ProfileOperations.giveRewards(data, { { kind = "Coins", amount = crate.repeatCoins } } :: any, nowUnix) ~= "Given" then
			return nil, nil
		end
		prize = { design = design.id, again = true, coins = crate.repeatCoins }
	elseif design and design.gear == nil then
		if not PlateOperations.grant(data, design.id, nowUnix) then
			return nil, nil
		end
		prize = { design = design.id }
	else
		local piece: any = if design then { slot = design.slot, rarity = PlateDesignConfig.GearRarity, look = design.gear }
			else ordinary(rarity :: string)
		local pieceId = ProfileOperations.grantPiece(data, piece)
		if pieceId == nil then
			return nil, nil
		end
		prize = { pieceId = pieceId, piece = piece }
		if design then
			prize.design, prize.again = design.id, plates.owned[design.id] ~= nil
			plates.owned[design.id] = plates.owned[design.id] or math.floor(nowUnix)
		end
	end
	ProfileOperations.useCrateItem(data, itemId)
	return prize, crate
end

-- Wears an owned plate design or bar skin. "" = the CENTRAL plates back, PlateDesignConfig.PlainBar = the plain bar back.
-- Returns whether it was done. (Gear is worn in GEAR.)
function PlateOperations.wear(data: ProfileData, id: any): boolean
	local plates = usable(data)
	if plates == nil or typeof(id) ~= "string" then
		return false
	end
	if id == "" then
		plates.worn = ""
		return true
	elseif id == PlateDesignConfig.PlainBar then
		plates.bar = ""
		return true
	end
	local design = PlateDesignConfig.find(id)
	if design == nil or plates.owned[id] == nil or design.kind == "Gear" then
		return false
	end
	if design.kind == "Bar" then
		plates.bar = id
	else
		plates.worn = id
	end
	return true
end

return PlateOperations
