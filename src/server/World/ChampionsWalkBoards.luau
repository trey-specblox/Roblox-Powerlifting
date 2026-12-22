--!strict
--[[
	ChampionsWalkBoards
	Server / World

	THE CHAMPIONS WALK'S SAVED CLASS LEADERBOARDS (user 2026-12-03: "We need a leaderboard for every weight class, and a
	top 3 podium of the users characters"; the ranking and podium picked 2026-12-22: "Best meet total", "Top 3
	characters"; GAME_DESIGN 44.6). Each of the eight class boards lists the players with the best MEET TOTAL in that
	class (the best total of ONE finished meet, Mock meets included: the same number as the Ranks page), top 10, and
	the top 3 stand on the class's podium as their own characters (ChampionsWalk.setPodium: the 1st dancing, the 2nd
	and 3rd standing). The MOST ROBUX SPENT board is not here: the game sells nothing yet.

	HOW THEY ARE SAVED: TimedLeaderboard, as the treadmill and Hercules Hold boards (the data design the user approved
	2026-10-27): one OrderedDataStore per class (CampusConfig.ChampionsWalk.leaderboard.storePrefix .. "59kg"), key =
	the UserId, value = the total in tenths of a kg, written only when it beats the stored one (UpdateAsync: two
	servers can never lower a best). The players' own saves are never written here.

	WHERE THE TOTALS COME FROM: the players' saves, read on the server (builds[class].bestTotalKg, raised only by
	ProfileOperations.raiseBestTotal after a finished meet). Every `checkSeconds` each online player's totals are
	compared with what was last sent for them; a higher one is sent. So a player's existing totals reach the boards
	when they join, and a new best a few seconds after their meet. Nothing here listens to a client.

	STUDIO: as TimedLeaderboard (memory-only boards unless Studio's API access is on; the footer says TEST BOARD). The
	Workspace attribute ChampionsWalkTestEntry = "59 kg|156|300" (class | UserId | total kg) adds an entry, Studio
	only, to look at full boards and podiums.

	PERFORMANCE: 8 stores read once every refreshSeconds each (spread out), one UpdateAsync per new best; the check is
	a few table reads a player every checkSeconds.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local WeightClassConfig = require(ConfigFolder:WaitForChild("WeightClassConfig"))
local TimedLeaderboard = require(script.Parent:WaitForChild("TimedLeaderboard"))
local LeaderboardScreen = require(script.Parent:WaitForChild("LeaderboardScreen"))
local ChampionsWalk = require(script.Parent:WaitForChild("ChampionsWalk"))
local PlayerDataService = require(script.Parent.Parent:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))

local ChampionsWalkBoards = {}

local CFG = CampusConfig.ChampionsWalk.leaderboard
local TENTHS = 10 -- (TimedLeaderboard's "ticks per second": here tenths of a kg)

-- One board per class, by the class's label ("59 kg").
local engines: { [string]: TimedLeaderboard.Leaderboard } = {}
-- What was last sent for each player in each class (kg), so only a higher total is sent again.
local sent: { [Player]: { [string]: number } } = {}

local function kgText(tenths: number): string
	local kg = tenths / TENTHS
	return if kg == math.floor(kg) then string.format("%d KG", kg) else string.format("%.1f KG", kg)
end

local function footerFor(mode: string?): (string, boolean)
	if mode == "memory" then
		return "TEST BOARD (STUDIO, NOT SAVED)", true
	elseif mode == "studio" then
		return "TEST BOARD (STUDIO_ STORES)", true
	end
	return "UPDATES EVERY FEW MINUTES", false
end

local function show(label: string)
	local engine = engines[label]
	if engine == nil then
		return
	end
	local header = string.upper(label)
	local rows: { LeaderboardScreen.Row } = {}
	local podium: { number } = {}
	for _, entry in ipairs(engine.entries("AllTime")) do
		table.insert(rows, {
			userId = entry.userId,
			name = engine.nameOf(entry.userId) or ("Player " .. entry.userId),
			value = kgText(entry.ticks),
		})
		if #podium < 3 then
			table.insert(podium, entry.userId)
		end
	end
	local footer, warn = footerFor(engine.mode())
	ChampionsWalk.setBoard(header, rows, footer, warn)
	ChampionsWalk.setPodium(header, podium)
end

local function storeKey(label: string): string
	-- (store names: "59 kg" -> "59kg", "120+ kg" -> "120pluskg")
	return (string.gsub(string.gsub(label, "%+", "plus"), "%s", ""))
end

-- Sends `player`'s best totals that are higher than what was last sent.
local function check(player: Player)
	local data = PlayerDataService.getData(player)
	if data == nil then
		return
	end
	local mine = sent[player] or {}
	sent[player] = mine
	local builds = (data :: any).builds
	if typeof(builds) ~= "table" then
		return
	end
	for label, engine in pairs(engines) do
		local build = builds[label]
		local total = if typeof(build) == "table" then build.bestTotalKg else nil
		if typeof(total) == "number" and total == total and total > 0 and total > (mine[label] or 0) then
			mine[label] = total
			engine.submit(player.UserId, player.Name, total)
		end
	end
end

local started = false
function ChampionsWalkBoards.start()
	if started then
		return
	end
	started = true
	for index, class in ipairs(WeightClassConfig.Classes) do
		local label = class.label
		engines[label] = TimedLeaderboard.new({
			name = "ChampionsWalkBoards " .. label,
			settings = {
				AllTimeStore = CFG.storePrefix .. storeKey(label),
				StudioPrefix = CFG.studioPrefix,
				TopCount = CFG.topCount,
				TicksPerSecond = TENTHS,
				MinSecondsToSave = 1, -- (a total of at least 1 kg)
				SaveRetries = CFG.saveRetries,
				RefreshSeconds = CFG.refreshSeconds,
			},
			maxSeconds = CFG.maxKg,
			boards = { "AllTime" },
			onUpdate = function()
				show(label)
			end,
		})
		-- (spread out: the eight reads don't all fall in the same minute)
		task.delay((index - 1) * CFG.refreshSeconds / #WeightClassConfig.Classes / 4, engines[label].start)
	end

	Players.PlayerRemoving:Connect(function(player)
		check(player)
		sent[player] = nil
	end)
	task.spawn(function()
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				check(player)
			end
			task.wait(CFG.checkSeconds)
		end
	end)

	-- STUDIO TEST SWITCH (never in the live game): "59 kg|156|300" puts UserId 156 on the 59 kg board with 300 kg.
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("ChampionsWalkTestEntry"):Connect(function()
			local text = Workspace:GetAttribute("ChampionsWalkTestEntry")
			if typeof(text) ~= "string" then
				return
			end
			local label, id, kg = string.match(text, "^(.-)|(%-?%d+)|([%d%.]+)$")
			local engine = if label then engines[label] else nil
			local userId, total = tonumber(id), tonumber(kg)
			if engine and userId and total then
				local ok, name = pcall(function()
					return Players:GetNameFromUserIdAsync(userId)
				end)
				engine.submit(userId, if ok and typeof(name) == "string" then name else "Player " .. userId, total)
			end
		end)
	end
end

return ChampionsWalkBoards
