--!strict
--[[
	BattlePassRemotes
	Shared / Progression

	The battle pass's screen (GAME_DESIGN §35.3, BattlePassConfig). Same pattern as the other remotes: the server creates
	them in code, the client waits for them. Every answer carries the fresh view.

		GetPass      client -> server (RemoteFunction)  -> PassView?
		ClaimPass    client -> server (RemoteFunction)  (track: "Free" | "Premium" | "Bonus", level: number)
			-> { outcome, view?, got? }
			"Claimed", "AlreadyClaimed", "NotReached", "NeedsPremium", "NotReady" (a reward still being made), "Full"
			(inventory full), "Busy", "Rejected".
		ClaimAll     client -> server (RemoteFunction)  -> { outcome, count, view? }
			Claims everything waiting. "Claimed", "Full" (some may still have been claimed), "Nothing", "Busy".
		BuyPass      client -> server (RemoteFunction)  (which: "Premium" | "PremiumPlus") -> outcome: string
			Asks to buy: the server checks it may be offered, then opens Roblox's own buying window. "Prompted", "Owned",
			"NotHere" (paid random items aren't allowed for this player), "Soon" (not on sale yet), "Over", "TooHigh" (the ten
			levels wouldn't all fit), "NoAnswer" (Roblox didn't say what they may buy), "Busy", "Rejected".
		PassChanged  server -> one client (RemoteEvent)  (PassView, News?)
			After pass XP was earned (News says how much and any new level), a purchase (News.bought) or an admin change.

	The server decides the XP, the levels and every reward; the client only asks.
]]

local BattlePassRemotes = {}

BattlePassRemotes.FOLDER_NAME = "BattlePassRemotes"

export type PassView = {
	season: number,
	xp: number,
	level: number,
	premium: boolean,
	free: { [string]: boolean },
	paid: { [string]: boolean },
	bonus: number,
	bonusClaimed: number,
	waiting: number,
	metToday: boolean,
	trainXp: number,
	-- Seconds until the season ends, or nil while no start date is set.
	endsIn: number?,
	-- Whether premium can be bought now: "Open", "Soon", "NotHere", "Over" or "Checking" (Roblox hasn't answered yet).
	sale: string,
	-- Premiums paid for that wait for the next season (one bought twice).
	kept: number,
	-- Paid crates that wait for room in the inventory.
	owed: number,
}
export type News = { gained: number, before: number, after: number, bought: string? }
export type RemoteSet = { get: RemoteFunction, claim: RemoteFunction, claimAll: RemoteFunction, buy: RemoteFunction, changed: RemoteEvent }

local function child(folder: Instance, name: string, className: string): Instance
	local existing = folder:FindFirstChild(name)
	if existing then
		return existing
	end
	local made = Instance.new(className)
	made.Name = name
	made.Parent = folder
	return made
end

function BattlePassRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(BattlePassRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = BattlePassRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	return {
		get = child(folder, "GetPass", "RemoteFunction") :: RemoteFunction,
		claim = child(folder, "ClaimPass", "RemoteFunction") :: RemoteFunction,
		claimAll = child(folder, "ClaimAll", "RemoteFunction") :: RemoteFunction,
		buy = child(folder, "BuyPass", "RemoteFunction") :: RemoteFunction,
		changed = child(folder, "PassChanged", "RemoteEvent") :: RemoteEvent,
	}
end

-- Waits for the remotes to replicate. Client only.
function BattlePassRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(BattlePassRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		get = folder:WaitForChild("GetPass") :: RemoteFunction,
		claim = folder:WaitForChild("ClaimPass") :: RemoteFunction,
		claimAll = folder:WaitForChild("ClaimAll") :: RemoteFunction,
		buy = folder:WaitForChild("BuyPass") :: RemoteFunction,
		changed = folder:WaitForChild("PassChanged") :: RemoteEvent,
	}
end

return BattlePassRemotes
