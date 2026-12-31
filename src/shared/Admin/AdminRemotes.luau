--!strict
--[[
	AdminRemotes
	Shared / Admin

	The admin panel's remotes. Same pattern as the other remotes: the server creates them in
	code, the client waits for them. Every player can see these and call them; the server
	(AdminService) checks the caller's account on every call and refuses everyone else.

		GetAdminPanel  client -> server  (targetUserId: number?) -> AdminView?
			The asking admin's panel, with the chosen player's stats (themself when nil), or nil for
			anyone else (the client then builds nothing).
		AdminAction    client -> server  (action: string, value: any) -> (ok, message, view?)
			On the admin's own account: "ResetSuitTests", "Coins" with a button id from
			AdminConfig.CoinButtons, "CrateRarity" with a rarity id or nil to turn it off, "GiveSuit"
			with a suit id, "ForceDrop" with a suit id or nil to turn it off, "PlayCelebration" with a
			CelebrationConfig id (plays it on their character), or "SetCelebration" with one (makes it theirs).
			On any player in the server (PLAYER STATS, value = { userId = ..., ... }): "SetStat" with
			`id` (an AdminConfig.StatFields id) and `value` (a number the server clamps), "QualifyState",
			"RefillDaily", "GiveCoinsTo" with `id` (a coin button id; coins are never an amount), and
			"GiveEntrance" with `id` (an EntranceConfig id: gives it and puts it on).
			"StartMeet" with a meet's number (AdminView.meets) starts it now, with whoever signed up.
			"StartAlone" with "State" or "Nationals" starts that one for the admin alone.
			"StartNationals" (no value) starts the next Nationals in NationalsConfig.ForceLeadSeconds, in every server.
			"SkipMeetToEnd" with a place (1-3, 4 = off the podium) ends the admin's own meet now in that place (saves
			nothing). "ForceLiftResult" with "Pass", "Fail" or nil (Studio only) forces every lift's result.
			GO TO and SETS (the admin's own): "GoTo" with an AdminPlacesConfig place id; "WearSet" with a GearStatsConfig set
			id; "WearLook" with a ShopConfig id; "UseMoves" with { Entrance?, Celebration?, Fail? = LoadoutConfig ids };
			"PlayMove" with { kind = "Entrance" | "Celebration" | "Leave", id }; "FinishSetQuest" and "StartSetOver" with a set
			person's id (GymQuestConfig.Lines): the step taken is done; their moves and quests as if never begun.
			"SureSpins" (no value): the next spin of each kind at Hype Man is the sure Legendary.
			CINEMATIC page (nothing saved, server FilmStudio): "FilmAdd", "FilmAct", "FilmMark", "FilmRemove", "FilmClear",
			"FilmState" and "FilmStateStop"; values as described there.
			BUY TEST page (server AdminBuy): "BuyTestFresh" (no value); "BuyTest" with { id = a StoreConfig or
			BattlePassConfig.Products key, value = "Buy" | "Take" }.
			DEV TOOLS (the admin's own): "SetFly" with true/false; "Spawn" with { id = a spawnables id, origin = the
			camera's Vector3, direction = its look Vector3 }; "UndoSpawn"; "ClearSpawned".
			BODY page (the admin's own look, never saved): "SetBodyPreview" with { classKg = an AdminConfig.BodyPreviewClasses
			kg, squat, deadlift, bench = 0..1 }, or nil for their own body again.
]]

local AdminRemotes = {}

AdminRemotes.FOLDER_NAME = "AdminRemotes"
AdminRemotes.GET = "GetAdminPanel"
AdminRemotes.ACTION = "AdminAction"

export type AdminView = {
	coins: number,
	-- What the admin's crates are set to give; nil when they roll normally.
	crateRarity: string?,
	-- The suit the admin's next meet will drop; nil for the normal chance.
	forcedDrop: string?,
	-- Everyone in the server, for the PLAYER STATS page's picker.
	players: { { userId: number, name: string } },
	-- The chosen player's stats; nil when they have left or their save hasn't loaded.
	target: TargetView?,
	-- Every meet, for START A MEET NOW: its number, name, how many signed up, whether it runs now.
	meets: { { index: number, label: string, signedUp: number, running: boolean } },
	-- STUDIO ONLY: "Pass" or "Fail" while every lift's result is forced (StudioForcePhaseResult), else nil.
	forcedLiftResult: string?,
	-- DEV TOOLS: whether the server lets the admin fly now, how many spawned things are out, and (only in the answer to
	-- the panel's first ask) everything that can be spawned.
	flying: boolean,
	spawnedCount: number,
	spawnables: { { id: string, label: string } }?,
	-- BODY page: the class and levels the admin's own body is shown at now (preview = false: their own body's).
	bodyPreview: BodyPreviewView?,
	-- The CINEMATIC page: the actors out now, in order (server FilmStudio).
	film: { string }?,
	-- BUY TEST: what is theirs of everything sold for Robux (server AdminBuy).
	bought: { [string]: boolean }?,
}

export type BodyPreviewView = {
	preview: boolean,
	classKg: number,
	squat: number,
	deadlift: number,
	bench: number,
}

-- One player's stats on the PLAYER STATS page. `values` by AdminConfig.StatFields id; `effective` the technique stats
-- through the curve, as the stats screen shows them.
export type TargetView = {
	userId: number,
	name: string,
	classKey: string,
	ladderTarget: number,
	qualified: boolean,
	coins: number,
	values: { [string]: number },
	effective: { [string]: number },
}

export type RemoteSet = {
	get: RemoteFunction,
	action: RemoteFunction,
}

function AdminRemotes.createOnServer(replicatedStorage: Instance): RemoteSet
	local folder = Instance.new("Folder")
	folder.Name = AdminRemotes.FOLDER_NAME
	local get = Instance.new("RemoteFunction")
	get.Name = AdminRemotes.GET
	get.Parent = folder
	local action = Instance.new("RemoteFunction")
	action.Name = AdminRemotes.ACTION
	action.Parent = folder
	folder.Parent = replicatedStorage
	return { get = get, action = action }
end

-- Waits for the remotes to replicate. Client only.
function AdminRemotes.waitForClient(replicatedStorage: Instance): RemoteSet
	local folder = replicatedStorage:WaitForChild(AdminRemotes.FOLDER_NAME, math.huge) :: Instance
	return {
		get = folder:WaitForChild(AdminRemotes.GET) :: RemoteFunction,
		action = folder:WaitForChild(AdminRemotes.ACTION) :: RemoteFunction,
	}
end

return AdminRemotes
