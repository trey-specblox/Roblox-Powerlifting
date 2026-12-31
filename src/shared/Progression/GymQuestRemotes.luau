--!strict
--[[
	GymQuestRemotes
	Shared / Progression

	The gym people's jobs (GymQuestConfig). Same pattern as the other remotes: the server creates them in code, the client
	waits for them.

		GetJobs    client -> server (RemoteFunction)  -> View?
			Today's jobs, for the talk, the marks over their heads and the quest list. Reads only.
		TakeJob    client -> server (RemoteFunction)  (personId) -> { outcome, view? }
			Takes the job that person has today. The server picks the job and checks the distance and the limits.
		FinishJob  client -> server (RemoteFunction)  (personId) -> { outcome, view?, gain? }
			Get paid for `personId`'s finished job: at that person, or, for a delivery, at the one it is for.
		JobNews    server -> one client (RemoteEvent)  (View)
			The numbers moved (a job counts along, or is ready). Display only.
]]

local GymQuestConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("GymQuestConfig"))

local GymQuestRemotes = {}

GymQuestRemotes.FOLDER_NAME = "GymQuestRemotes"
GymQuestRemotes.GET = "GetJobs"
GymQuestRemotes.TAKE = "TakeJob"
GymQuestRemotes.FINISH = "FinishJob"
GymQuestRemotes.NEWS = "JobNews"

-- `state`: "Offer" (ask them), "Active", "Ready" (go and get paid), "Paid" (done for today), "Locked" (a set quest: the
-- character's moves come first; `has` says which of them you own, by id).
export type JobView = { job: number, progress: number, state: string, has: { [string]: boolean }?,
	gain: GymQuestConfig.Gain? } -- what a daily job adds to this lifter now (server JobPay)
-- `reset`: RESET DAILY QUESTS now (server QuestReset.state): "Open", "Waiting", "Nothing", "Used", or "Soon" (not on sale).
export type View = { jobs: { [string]: JobView }, active: number, paid: number, resetIn: number, reset: string,
	resetsWaiting: number } -- resets paid for and not used yet
export type RemoteSet = { get: RemoteFunction, take: RemoteFunction, finish: RemoteFunction, news: RemoteEvent }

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

function GymQuestRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(GymQuestRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = GymQuestRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	return {
		get = child(folder, GymQuestRemotes.GET, "RemoteFunction") :: RemoteFunction,
		take = child(folder, GymQuestRemotes.TAKE, "RemoteFunction") :: RemoteFunction,
		finish = child(folder, GymQuestRemotes.FINISH, "RemoteFunction") :: RemoteFunction,
		news = child(folder, GymQuestRemotes.NEWS, "RemoteEvent") :: RemoteEvent,
	}
end

-- Waits for the remotes to replicate. Client only.
function GymQuestRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(GymQuestRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		get = folder:WaitForChild(GymQuestRemotes.GET) :: RemoteFunction,
		take = folder:WaitForChild(GymQuestRemotes.TAKE) :: RemoteFunction,
		finish = folder:WaitForChild(GymQuestRemotes.FINISH) :: RemoteFunction,
		news = folder:WaitForChild(GymQuestRemotes.NEWS) :: RemoteEvent,
	}
end

return GymQuestRemotes
