--!strict
--[[
	HerculesHoldRemotes
	Shared / World

	The Hercules Hold's remotes (GAME_DESIGN §45). The server creates them in code, the client waits for them.

		Begin   server -> one client  (run: RunInfo)
			You are on the rig: the columns are rising; the first checks follow in Next.
		Next    server -> one client  (runId: number, index: number, challenge)
			A check to run as soon as the one before it is hit (sent AheadCount ahead).
		Press   client -> server  (runId: number, index: number, pressTime: number?)
			The press on check `index`, timed from that check's start (nil: it ran out). The server judges it.
		Result  server -> one client  (runId: number, seconds: number, best: number?, rank: number?)
			The run is over (the server's time); `best` is this player's best this server, `rank` their place on the
			board if they are on it.
		Leave   client -> server  ()
			Step off before the run starts or give up during it (counts as the end of the run).
]]

local HerculesHoldRemotes = {}

HerculesHoldRemotes.FOLDER_NAME = "HerculesHoldRemotes"

export type RunInfo = { runId: number, riseSeconds: number, rig: Instance }

export type RemoteSet = {
	begin: RemoteEvent,
	next: RemoteEvent,
	press: RemoteEvent,
	result: RemoteEvent,
	leave: RemoteEvent,
}

local NAMES = { begin = "Begin", next = "Next", press = "Press", result = "Result", leave = "Leave" }

function HerculesHoldRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(HerculesHoldRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = HerculesHoldRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	local set = {}
	for key, name in pairs(NAMES) do
		local remote = (folder :: Instance):FindFirstChild(name)
		if remote == nil then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		set[key] = remote
	end
	return (set :: any) :: RemoteSet
end

function HerculesHoldRemotes.waitOnClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(HerculesHoldRemotes.FOLDER_NAME)
	local set = {}
	for key, name in pairs(NAMES) do
		set[key] = folder:WaitForChild(name)
	end
	return (set :: any) :: RemoteSet
end

return HerculesHoldRemotes
