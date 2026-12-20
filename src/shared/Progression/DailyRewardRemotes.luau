--!strict
--[[
	DailyRewardRemotes
	Shared / Progression

	The Daily Rewards screen (GAME_DESIGN §47, DailyRewardConfig). Same pattern as the other remotes: the server creates
	them in code, the client waits for them. Every answer carries the fresh view.

		GetRewards   client -> server (RemoteFunction)  -> DailyRewardView?
		ClaimDaily   client -> server (RemoteFunction)  -> { outcome, day?, view?, got? }  (`got`: the grants given,
			mysteries already rolled)
			Claims today's calendar day. "Claimed", "AlreadyClaimed", "Full" (inventory full), "Busy", "Rejected".
		ClaimPlay    client -> server (RemoteFunction)  (tierId: string) -> { outcome, view? }
			Claims a playtime tier. "Claimed", "AlreadyClaimed", "NotReady", "Full", "Busy", "Rejected".
		RewardsChanged server -> one client (RemoteEvent)  (DailyRewardView)
			The view after the playtime tick or an admin change, so the button's "!" shows without asking.

	The server decides the day, the time played and every grant; the client only asks.
]]

local DailyRewardRemotes = {}

DailyRewardRemotes.FOLDER_NAME = "DailyRewardRemotes"

-- Seconds are relative to the server's clock when it answered.
export type DailyRewardView = {
	day: number,
	claimable: boolean,
	streak: number,
	resetIn: number,
	playSeconds: number,
	playClaimed: { [string]: boolean },
	-- Coin boosts waiting, biggest first (a meet that pays coins uses one meet of the first).
	coinBoosts: { { factor: number, meets: number } },
}
export type RemoteSet = { get: RemoteFunction, claimDaily: RemoteFunction, claimPlay: RemoteFunction, changed: RemoteEvent }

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

function DailyRewardRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(DailyRewardRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = DailyRewardRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	return {
		get = child(folder, "GetRewards", "RemoteFunction") :: RemoteFunction,
		claimDaily = child(folder, "ClaimDaily", "RemoteFunction") :: RemoteFunction,
		claimPlay = child(folder, "ClaimPlay", "RemoteFunction") :: RemoteFunction,
		changed = child(folder, "RewardsChanged", "RemoteEvent") :: RemoteEvent,
	}
end

-- Waits for the remotes to replicate. Client only.
function DailyRewardRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(DailyRewardRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		get = folder:WaitForChild("GetRewards") :: RemoteFunction,
		claimDaily = folder:WaitForChild("ClaimDaily") :: RemoteFunction,
		claimPlay = folder:WaitForChild("ClaimPlay") :: RemoteFunction,
		changed = folder:WaitForChild("RewardsChanged") :: RemoteEvent,
	}
end

return DailyRewardRemotes
