--!strict
--[[
	StoreRemotes
	Shared / Economy

	The STORE's remotes (StoreConfig, server StoreService). The server creates them in code, the client waits for them.

		GetStore      client -> server  () -> View?       what this player owns and what can be bought. Reads only
		BuyStore      client -> server  (key: string, pan: number?) -> outcome   the server checks it and opens Roblox's own buying window (`pan`: 2 = a COOK SKIP for the second pan)
		ShowPurchase  client -> server  (key: string) -> seconds    plays the scene of what was just bought on their own body (PurchaseShow)
		StoreChanged  server -> client  (view, bought: string?)    after a purchase (`bought` = its key), or when it changed
		ExtraBought   server -> client  (key: string)   a luck spin, a quest reset or a cook skip (StoreConfig.Extras) is theirs. BuyStore takes these keys too
]]

local StoreRemotes = {}

StoreRemotes.FOLDER_NAME = "StoreRemotes"

-- Each item's state: "Open" (can be bought), "Owned", "Have" (a pack whose three moves they already won) or "Soon".
export type View = { [string]: string }
export type RemoteSet = { get: RemoteFunction, buy: RemoteFunction, show: RemoteFunction, changed: RemoteEvent, extra: RemoteEvent }

local SPEC = { get = { "GetStore", "RemoteFunction" }, buy = { "BuyStore", "RemoteFunction" }, show = { "ShowPurchase", "RemoteFunction" }, changed = { "StoreChanged", "RemoteEvent" },
	extra = { "ExtraBought", "RemoteEvent" } }

function StoreRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(StoreRemotes.FOLDER_NAME)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = StoreRemotes.FOLDER_NAME
		made.Parent = replicatedStorage
		folder = made
	end
	local set: { [string]: any } = {}
	for key, spec in pairs(SPEC) do
		local remote = (folder :: Instance):FindFirstChild(spec[1])
		if remote == nil then
			local made = Instance.new(spec[2]) :: any
			made.Name = spec[1]
			made.Parent = folder
			remote = made
		end
		set[key] = remote
	end
	return set :: any
end

function StoreRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(StoreRemotes.FOLDER_NAME, math.huge) :: Instance
	local set: { [string]: any } = {}
	for key, spec in pairs(SPEC) do
		set[key] = folder:WaitForChild(spec[1])
	end
	return set :: any
end

return StoreRemotes
