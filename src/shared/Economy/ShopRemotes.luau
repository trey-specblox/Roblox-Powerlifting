--!strict
--[[
	ShopRemotes
	Shared / Economy

	The Shop's remotes (GAME_DESIGN.md 30.6, the money system's step 4). Same
	pattern as the other remotes: the server creates them in code, the client
	waits for them.

		OpenShop   server -> one client
			The player held E at the Shop's counter: open the menu.
		GetShop    client -> server  () -> ShopView?
			The asking player's coins. Read only.
		BuyCrate   client -> server  (crateId: string) -> (ok, message, view, itemId?)
			Asks to buy one of the gear crates (GAME_DESIGN §35.12): it goes into the Inventory
			unopened (user 2026-11-29: "When a player buys a crate I want them to have to go to
			inventory, and press on the crate to open it"). The server checks the crate, the
			coins and the counter; the client only says which crate.
		OpenCrateItem  client -> server  (itemId: string) -> (ok, message, pieceId?, piece?, crateId?, prize?)
			Asks to open one unopened crate from the Inventory, anywhere. The server checks the
			item is the player's crate and rolls what is inside itself (from that crate, with
			their luck); the client only says which item. A season crate (plate designs, PlateDesignConfig.Crates)
			answers with `prize` { design?, coins? } instead of a piece.

	The Shop's gear models for the menu's previews are copied by the server
	into ReplicatedStorage[PREVIEWS_NAME] (the templates live in ServerStorage), and the
	crate for its opening intro into ReplicatedStorage[CRATE_MODEL_NAME].
]]

local ShopRemotes = {}

ShopRemotes.FOLDER_NAME = "ShopRemotes"
ShopRemotes.OPEN = "OpenShop"
ShopRemotes.GET = "GetShop"
ShopRemotes.CRATE = "BuyCrate"
ShopRemotes.OPEN_ITEM = "OpenCrateItem"
ShopRemotes.PREVIEWS_NAME = "ShopPreviews"
ShopRemotes.CRATE_MODEL_NAME = "ShopGearCrate"

export type ShopView = {
	coins: number,
}

export type RemoteSet = {
	open: RemoteEvent,
	get: RemoteFunction,
	crate: RemoteFunction,
	openItem: RemoteFunction,
}

function ShopRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(ShopRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = ShopRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	local function make(name: string, className: string): Instance
		local existing = (folder :: Instance):FindFirstChild(name)
		if existing then
			return existing
		end
		local made = Instance.new(className)
		made.Name = name
		made.Parent = folder
		return made
	end
	return {
		open = make(ShopRemotes.OPEN, "RemoteEvent") :: RemoteEvent,
		get = make(ShopRemotes.GET, "RemoteFunction") :: RemoteFunction,
		crate = make(ShopRemotes.CRATE, "RemoteFunction") :: RemoteFunction,
		openItem = make(ShopRemotes.OPEN_ITEM, "RemoteFunction") :: RemoteFunction,
	}
end

-- Waits for the remotes to replicate. Client only.
function ShopRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(ShopRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		open = folder:WaitForChild(ShopRemotes.OPEN) :: RemoteEvent,
		get = folder:WaitForChild(ShopRemotes.GET) :: RemoteFunction,
		crate = folder:WaitForChild(ShopRemotes.CRATE) :: RemoteFunction,
		openItem = folder:WaitForChild(ShopRemotes.OPEN_ITEM) :: RemoteFunction,
	}
end

return ShopRemotes
