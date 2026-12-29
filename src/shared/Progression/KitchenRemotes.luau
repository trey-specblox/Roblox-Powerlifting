--!strict
--[[
	KitchenRemotes
	Shared / Progression

	Steaks and the Kitchen (GAME_DESIGN §40.7). Same pattern as the other remotes: the server creates them in code, the
	client waits for them. Every answer carries the fresh KitchenView (the cooker and the steak boost).

		GetKitchen   client -> server (RemoteFunction)  -> KitchenView?
			The cooker and the boost, for the cooker's menu and the boost timer. Reads only.
		Cook         client -> server (RemoteFunction)  (steaks: number, kind: "Steak" | "Meal" | nil, hours: number?) -> { outcome, balance?, view? }
			Pay for that many steaks (or meet meals) and start cooking. The server checks the count, the kind and the
			coins; the price and the cooking time come from KitchenConfig.
		Eat          client -> server (RemoteFunction)  -> { outcome, percent?, kind?, view? }
			Eat the finished cook: its boost starts (steaks: training; meals: meets), replacing one of that kind.
		Collect      client -> server (RemoteFunction)  -> { outcome, itemId?, view? }
			Ask the chef for the finished cook: it goes into the INVENTORY as a food item (GAME_DESIGN §42).
		UseCookSkip  client -> server (RemoteFunction)  -> { outcome, left?, view? }
			Use one cook skip (won from the gym people): what is cooking is ready now.
		SceneSeen    client -> server (RemoteFunction)  -> KitchenView?
			The chef scene played to the end: from now on it can be skipped (only a skip button; nothing to gain).
]]

local KitchenRemotes = {}

KitchenRemotes.FOLDER_NAME = "KitchenRemotes"
KitchenRemotes.GET = "GetKitchen"
KitchenRemotes.COOK = "Cook"
KitchenRemotes.EAT = "Eat"
KitchenRemotes.SCENE_SEEN = "SceneSeen"
KitchenRemotes.COLLECT = "Collect"
KitchenRemotes.SKIP = "UseCookSkip"

-- Seconds are relative to the server's clock at the moment it answered.
export type KitchenView = {
	steaks: number,
	kind: string, -- "Steak" or "Meal": what is in the cooker
	readyIn: number,
	cookSeconds: number,
	boostPercent: number,
	boostLeft: number,
	boostSteaks: number,
	mealPercent: number,
	mealLeft: number,
	mealCount: number,
	sceneSeen: boolean,
	skips: number, -- cook skips left (won from the gym people)
	second: { steaks: number, kind: string, readyIn: number, cookSeconds: number, cookHours: number }, -- the second pan
	cookHours: number, -- the cook's length (the cook timer): how long its boost will last
}
export type RemoteSet = { get: RemoteFunction, cook: RemoteFunction, eat: RemoteFunction, sceneSeen: RemoteFunction,
	collect: RemoteFunction, skip: RemoteFunction }

local function child(folder: Instance, name: string): RemoteFunction
	local existing = folder:FindFirstChild(name)
	if existing then
		return existing :: RemoteFunction
	end
	local made = Instance.new("RemoteFunction")
	made.Name = name
	made.Parent = folder
	return made
end

function KitchenRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(KitchenRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = KitchenRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	return {
		get = child(folder, KitchenRemotes.GET),
		cook = child(folder, KitchenRemotes.COOK),
		eat = child(folder, KitchenRemotes.EAT),
		sceneSeen = child(folder, KitchenRemotes.SCENE_SEEN),
		collect = child(folder, KitchenRemotes.COLLECT),
		skip = child(folder, KitchenRemotes.SKIP),
	}
end

-- Waits for the remotes to replicate. Client only.
function KitchenRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(KitchenRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		get = folder:WaitForChild(KitchenRemotes.GET) :: RemoteFunction,
		cook = folder:WaitForChild(KitchenRemotes.COOK) :: RemoteFunction,
		eat = folder:WaitForChild(KitchenRemotes.EAT) :: RemoteFunction,
		sceneSeen = folder:WaitForChild(KitchenRemotes.SCENE_SEEN) :: RemoteFunction,
		collect = folder:WaitForChild(KitchenRemotes.COLLECT) :: RemoteFunction,
		skip = folder:WaitForChild(KitchenRemotes.SKIP) :: RemoteFunction,
	}
end

return KitchenRemotes
