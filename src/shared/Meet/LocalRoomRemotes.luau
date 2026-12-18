--!strict
--[[
	LocalRoomRemotes
	Shared / Meet

	The Local & Regional meet room's remotes (GAME_DESIGN §46). The server creates them, the client waits for them.
	Clients only ASK; LocalRoomService checks every request (is this player the host, seated in that zone, ...).

		LocalRoomZone    server -> client  (ZoneView?)
			The zone this player is seated in, or nil when they are not seated (the zone panel).
		LocalRoomStart   client -> server  (no arguments)
			"Start our meet now" (the host only).
		LocalRoomKick    client -> server  (userId: number)
			"Take this player out of our zone" (the host only).
		LocalRoomLeave   client -> server  (no arguments)
			"Take me out of my zone."
		LocalRoomInvitePlayer  client -> server  (userId: number)
			"Invite this player in the server to my zone" (user 2026-12-17: invite from the server's player list).
		LocalRoomInvited       server -> client  (Invite?)
			Someone invited this player: the small popup at the top left (nil: take it away).
		LocalRoomInviteAnswer  client -> server  (inviteId: number, join: boolean)
			JOIN (taken into that zone) or no thanks.
]]

local LocalRoomRemotes = {}

LocalRoomRemotes.FOLDER_NAME = "LocalRoomRemotes"
LocalRoomRemotes.ZONE = "LocalRoomZone"
LocalRoomRemotes.START = "LocalRoomStart"
LocalRoomRemotes.KICK = "LocalRoomKick"
LocalRoomRemotes.LEAVE = "LocalRoomLeave"
LocalRoomRemotes.INVITE_PLAYER = "LocalRoomInvitePlayer"
LocalRoomRemotes.INVITED = "LocalRoomInvited"
LocalRoomRemotes.INVITE_ANSWER = "LocalRoomInviteAnswer"

local NAMES = { LocalRoomRemotes.ZONE, LocalRoomRemotes.START, LocalRoomRemotes.KICK, LocalRoomRemotes.LEAVE,
	LocalRoomRemotes.INVITE_PLAYER, LocalRoomRemotes.INVITED, LocalRoomRemotes.INVITE_ANSWER }

-- An invite on the invited player's screen.
export type Invite = {
	id: number,
	-- Who invited them (display name) and where to ("MEET 3 · LOCAL MEET", "STATE MEET").
	fromName: string,
	where: string,
	-- When it runs out (server time).
	expiresAt: number,
}

export type Seated = {
	userId: number,
	name: string,
	host: boolean,
}

export type ZoneView = {
	index: number,
	-- "LOCAL MEET" or "REGIONAL MEET"
	levelLabel: string,
	regional: boolean,
	-- The State join zone in the State arena (user 2026-12-17): no host, START or KICK; starts on the State timer.
	state: boolean,
	-- Up to the first eight seated; `seatedCount` is how many there are in all (State has 40 seats).
	seated: { Seated },
	seatedCount: number,
	maxSeats: number,
	-- When the zone starts by itself (server time), or nil while nobody has sat down yet.
	startsAt: number?,
	-- Whether THIS player is the host.
	youHost: boolean,
	-- Set while every meet hall is busy: the zone waits for one.
	waitingForHall: boolean,
}

export type RemoteSet = {
	zone: RemoteEvent,
	start: RemoteEvent,
	kick: RemoteEvent,
	leave: RemoteEvent,
	invitePlayer: RemoteEvent,
	invited: RemoteEvent,
	inviteAnswer: RemoteEvent,
}

local function collect(folder: Instance): RemoteSet
	local function get(name: string): RemoteEvent
		return folder:WaitForChild(name) :: RemoteEvent
	end
	return {
		zone = get(LocalRoomRemotes.ZONE),
		start = get(LocalRoomRemotes.START),
		kick = get(LocalRoomRemotes.KICK),
		leave = get(LocalRoomRemotes.LEAVE),
		invitePlayer = get(LocalRoomRemotes.INVITE_PLAYER),
		invited = get(LocalRoomRemotes.INVITED),
		inviteAnswer = get(LocalRoomRemotes.INVITE_ANSWER),
	}
end

function LocalRoomRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:FindFirstChild(LocalRoomRemotes.FOLDER_NAME)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = LocalRoomRemotes.FOLDER_NAME
		created.Parent = replicatedStorage
		folder = created
	end
	assert(folder ~= nil)
	for _, name in ipairs(NAMES) do
		if folder:FindFirstChild(name) == nil then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	return collect(folder)
end

function LocalRoomRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	return collect(replicatedStorage:WaitForChild(LocalRoomRemotes.FOLDER_NAME))
end

return LocalRoomRemotes
