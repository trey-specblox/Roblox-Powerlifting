--!strict
--[[
	TimedLeaderboard
	Server / World

	The saved "best time" leaderboards, shared by the treadmill rhythm game
	(CardioRhythmLeaderboard, GAME_DESIGN §27) and the Hercules Hold
	(HerculesHold, GAME_DESIGN §45). This module only keeps the numbers; each
	game draws its own boards from them (onUpdate).

	HOW THEY ARE SAVED (the data design the user approved, 2026-10-27)
	One OrderedDataStore per board, key = the player's UserId, value = their best
	time in ticks (TicksPerSecond per second). The player's own save
	(PlayerDataService) is not touched. A time is written only if it beats the
	stored one (UpdateAsync, so two servers can never lower a best). The weekly
	board is a new store each week, named after its Monday (00:00 UTC), so it
	"resets" without deleting anything.

	WHERE THE TIMES COME FROM
	Only server code calls submit(), with a time its own clock measured. Nothing
	here listens to a client.

	STUDIO
	Studio runs never reach the live boards. With Studio's API access on, the
	boards use stores named "<StudioPrefix>..."; with it off (the usual case) they
	live in memory only and vanish when Play stops (mode() says which).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AdminAccounts = require(script.Parent.Parent:WaitForChild("Admin"):WaitForChild("AdminAccounts"))

local TimedLeaderboard = {}

local DAY = 86400
local WEEK = 7 * DAY
local FIRST_MONDAY = 4 * DAY -- 1970-01-05 00:00 UTC (1 January 1970 was a Thursday)

export type Entry = { userId: number, ticks: number }

export type Settings = {
	AllTimeStore: string,
	WeeklyStorePrefix: string?, -- needed only when the boards include "Weekly"
	StudioPrefix: string,
	TopCount: number,
	TicksPerSecond: number,
	MinSecondsToSave: number,
	SaveRetries: number,
	RefreshSeconds: number,
}

export type Options = {
	name: string, -- for warnings: "[name] ..."
	settings: Settings,
	maxSeconds: number, -- a time is capped here before it is saved
	boards: { string }?, -- default { "AllTime", "Weekly" }
	-- Called (on the server) whenever a board's entries change: after a read, a new week or a just-saved best.
	onUpdate: (board: string, entries: { Entry }) -> (),
	-- Called once the mode ("live", "studio" or "memory") is known, before the first onUpdate.
	onReady: ((mode: string) -> ())?,
}

export type Leaderboard = {
	submit: (userId: number, username: string, seconds: number) -> (),
	start: () -> (),
	mode: () -> string?,
	entries: (board: string) -> { Entry },
	nameOf: (userId: number) -> string?,
	weekStart: (t: number) -> number,
	storeName: (board: string, t: number) -> string,
	formatTime: (ticks: number) -> string,
	boards: { string },
}

type Job = { userId: number, ticks: number, at: number } -- at: os.time() when the run ended (picks its week)

-- The Monday 00:00 UTC that starts the week containing `t` (seconds since 1970).
function TimedLeaderboard.weekStart(t: number): number
	return FIRST_MONDAY + math.floor((t - FIRST_MONDAY) / WEEK) * WEEK
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	local deadline = os.clock() + 30
	while DataStoreService:GetRequestBudgetForRequestType(requestType) < 1 and os.clock() < deadline do
		task.wait(1)
	end
end

function TimedLeaderboard.new(options: Options): Leaderboard
	local Settings = options.settings
	local BOARDS = options.boards or { "AllTime", "Weekly" }
	local logName = options.name

	-- "live" (the real stores), "studio" (Studio_ stores) or "memory" (Studio without API access); nil until known.
	local mode: string? = nil
	local memory: { [string]: { [string]: number } } = {}
	local boards: { [string]: { store: string, entries: { Entry } } } = {}
	local names: { [number]: string } = {}
	local queue: { Job } = {}
	local busy = false
	local started = false

	local self = { boards = BOARDS } :: Leaderboard

	self.weekStart = TimedLeaderboard.weekStart

	function self.storeName(board: string, t: number): string
		local base = if board == "Weekly"
			then (Settings.WeeklyStorePrefix or (Settings.AllTimeStore .. "_Week_"))
				.. (os.date("!%Y-%m-%d", TimedLeaderboard.weekStart(t)) :: string)
			else Settings.AllTimeStore
		return if mode == "studio" then Settings.StudioPrefix .. base else base
	end

	function self.formatTime(ticks: number): string
		local tenths = math.max(0, math.floor(ticks * 10 / Settings.TicksPerSecond + 0.5))
		local seconds = tenths // 10
		return string.format("%d:%02d.%d", seconds // 60, seconds % 60, tenths % 10)
	end

	function self.mode(): string?
		return mode
	end

	function self.entries(board: string): { Entry }
		local state = boards[board]
		return if state then state.entries else {}
	end

	function self.nameOf(userId: number): string?
		return names[userId]
	end

	-- Keeps `ticks` as the player's best in `store` unless a better one is there. True when it is safely stored.
	local function saveBest(store: string, userId: number, ticks: number): boolean
		local key = tostring(userId)
		if mode == "memory" then
			local board = memory[store] or {}
			memory[store] = board
			board[key] = math.max(board[key] or 0, ticks)
			return true
		end
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, err = pcall(function()
			DataStoreService:GetOrderedDataStore(store):UpdateAsync(key, function(old: any): any
				if typeof(old) == "number" and old >= ticks then
					return nil -- not a new best: write nothing
				end
				return ticks
			end)
		end)
		if not ok then
			warn(string.format("[%s] saving %d to %s failed: %s", logName, userId, store, tostring(err)))
		end
		return ok
	end

	local function readTop(store: string): { Entry }?
		local entries: { Entry } = {}
		if mode == "memory" then
			for key, ticks in pairs(memory[store] or {}) do
				table.insert(entries, { userId = tonumber(key) :: number, ticks = ticks })
			end
		else
			waitForBudget(Enum.DataStoreRequestType.GetSortedAsync)
			local ok, result = pcall(function()
				return DataStoreService:GetOrderedDataStore(store):GetSortedAsync(false, Settings.TopCount + 1):GetCurrentPage() -- (one more: the owner's is left out)
			end)
			if not ok then
				warn(string.format("[%s] reading %s failed: %s", logName, store, tostring(result)))
				return nil
			end
			for _, item in ipairs(result) do
				local userId = tonumber(item.key)
				if userId and typeof(item.value) == "number" and not AdminAccounts.isUnofficial(userId) then
					table.insert(entries, { userId = userId, ticks = item.value })
				end
			end
		end
		table.sort(entries, function(a, b)
			return a.ticks > b.ticks
		end)
		while #entries > Settings.TopCount do
			table.remove(entries)
		end
		return entries
	end

	-- In Studio, find out whether the DataStores answer (API access on) or not.
	local function detectMode(): string
		if not RunService:IsStudio() then
			return "live"
		end
		local ok = pcall(function()
			DataStoreService:GetOrderedDataStore(Settings.StudioPrefix .. Settings.AllTimeStore):GetAsync("Probe")
		end)
		return if ok then "studio" else "memory"
	end

	local function resolveNames(entries: { Entry })
		for _, entry in ipairs(entries) do
			if names[entry.userId] == nil then
				local ok, name = pcall(function()
					return Players:GetNameFromUserIdAsync(entry.userId)
				end)
				if ok and typeof(name) == "string" then
					names[entry.userId] = name
				end
			end
		end
	end

	-- A just-saved time goes on the board at once (the next read confirms it).
	local function merge(board: string, userId: number, ticks: number)
		local entries = boards[board].entries
		for index, entry in ipairs(entries) do
			if entry.userId == userId then
				if entry.ticks >= ticks then
					return
				end
				table.remove(entries, index)
				break
			end
		end
		table.insert(entries, { userId = userId, ticks = ticks })
		table.sort(entries, function(a, b)
			return a.ticks > b.ticks
		end)
		while #entries > Settings.TopCount do
			table.remove(entries)
		end
	end

	local function refresh()
		for _, board in ipairs(BOARDS) do
			local state = boards[board]
			local store = self.storeName(board, os.time())
			if store ~= state.store then
				-- A new week: an empty board until the new store is read.
				state.store = store
				state.entries = {}
			end
			local entries = readTop(store)
			if entries and state.store == store then
				resolveNames(entries)
				state.entries = entries
			end
			options.onUpdate(board, state.entries)
		end
	end

	local function work()
		if busy then
			return
		end
		busy = true
		while #queue > 0 do
			local job = table.remove(queue, 1) :: Job
			for _, board in ipairs(BOARDS) do
				-- Named here, not in submit(): only now is it certain whether these are Studio_ stores.
				local store = self.storeName(board, job.at)
				for try = 1, Settings.SaveRetries do
					if saveBest(store, job.userId, job.ticks) then
						if boards[board].store == store then
							merge(board, job.userId, job.ticks)
							options.onUpdate(board, boards[board].entries)
						end
						break
					elseif try < Settings.SaveRetries then
						task.wait(2 ^ try)
					end
				end
			end
		end
		busy = false
	end

	--[[
		A run is over: `seconds` is the server's own measure of it. Saved on every
		board where it is the player's best.
	]]
	function self.submit(userId: number, username: string, seconds: number)
		if typeof(userId) ~= "number" or typeof(seconds) ~= "number" or seconds ~= seconds then
			return
		end
		-- Studio's test players have negative ids; real players never do.
		if userId <= 0 and not RunService:IsStudio() then
			return
		end
		if seconds < Settings.MinSecondsToSave or AdminAccounts.isUnofficial(userId) then
			return
		end
		local ticks = math.floor(math.min(seconds, options.maxSeconds) * Settings.TicksPerSecond)
		names[userId] = username
		table.insert(queue, { userId = userId, ticks = ticks, at = os.time() })
		if mode ~= nil then
			task.spawn(work)
		end
	end

	function self.start()
		if started then
			return
		end
		started = true
		Players.PlayerAdded:Connect(function(player)
			names[player.UserId] = player.Name
		end)
		-- Before a live server shuts down, give the waiting saves time to finish.
		game:BindToClose(function()
			local deadline = os.clock() + 25
			while (#queue > 0 or busy) and os.clock() < deadline do
				task.wait(0.5)
			end
		end)
		task.spawn(function()
			mode = detectMode()
			print(string.format("[%s] boards: %s", logName, mode :: string))
			for _, board in ipairs(BOARDS) do
				boards[board] = { store = self.storeName(board, os.time()), entries = {} }
			end
			if options.onReady then
				options.onReady(mode :: string)
			end
			task.spawn(work)
			while true do
				refresh()
				task.wait(Settings.RefreshSeconds)
			end
		end)
	end

	return self
end

return TimedLeaderboard
