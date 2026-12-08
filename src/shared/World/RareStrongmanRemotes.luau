--!strict
--[[
	RareStrongmanRemotes
	Shared / World

	The rare strongman's remotes (GAME_DESIGN §45). The server creates them in code, the client waits for them.

		Arrived  server -> all   (news: { stock: number, leavesAt: number })
			He is on the beach (the news line with a GO button).
		Left     server -> all   ()
			He has gone (the shop closes).
		Stock    server -> all   (stock: number)
			Boosters left in his bag (after a purchase).
		GetBag   client -> server  () -> BagView?
			What he sells and for how much, the stock and your coins. Read only. Nil when he is not here.
		Buy      client -> server  (size: string, minutes: number, qty: number) -> (ok: boolean, message: string, BagView?)
			Asks to buy `qty` boosters of `size` lasting `minutes`. The server checks that he is here, that you stand by
			him, the stock, the price (its own) and your coins; the boosters go into your inventory.
]]

local RareStrongmanRemotes = {}

RareStrongmanRemotes.FOLDER_NAME = "RareStrongmanRemotes"

export type BagView = {
	stock: number,
	coins: number,
	leavesAt: number,
	boosters: { { id: string, name: string, percent: number, prices: { [string]: number } } },
	durations: { number },
}

export type RemoteSet = {
	arrived: RemoteEvent,
	left: RemoteEvent,
	stock: RemoteEvent,
	getBag: RemoteFunction,
	buy: RemoteFunction,
}

local SPEC = {
	arrived = { "Arrived", "RemoteEvent" },
	left = { "Left", "RemoteEvent" },
	stock = { "Stock", "RemoteEvent" },
	getBag = { "GetBag", "RemoteFunction" },
	buy = { "Buy", "RemoteFunction" },
}

function RareStrongmanRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(RareStrongmanRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = RareStrongmanRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	local set = {}
	for key, spec in pairs(SPEC) do
		local remote = (folder :: Instance):FindFirstChild(spec[1])
		if remote == nil then
			remote = Instance.new(spec[2])
			remote.Name = spec[1]
			remote.Parent = folder
		end
		set[key] = remote
	end
	return (set :: any) :: RemoteSet
end

function RareStrongmanRemotes.waitOnClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(RareStrongmanRemotes.FOLDER_NAME)
	local set = {}
	for key, spec in pairs(SPEC) do
		set[key] = folder:WaitForChild(spec[1])
	end
	return (set :: any) :: RemoteSet
end

return RareStrongmanRemotes
