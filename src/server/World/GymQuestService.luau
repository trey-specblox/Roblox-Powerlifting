--!strict
--[[
	GymQuestService
	Server / World

	THE GYM PEOPLE'S JOBS (GymQuestConfig, user 2026-12-23): which job each person has for each player today, counting
	them, and paying them. The records are in the save (ProfileOperations.takeGymJob, addGymJobProgress, payGymJob).

		- once a second, for every player: training (TrainingStationService.trainingLift), on a cardio machine
		  (CardioMachineService.ridingKind) or in a room (the gym's own Room_ parts) moves the jobs that count it
		- good lifts and cooks are counted where they are saved (ProfileOperations.addQuestGoodLifts, startCook)
		- a player who takes a job or is paid must stand near that person (the one a delivery is for, for a delivery)

	SERVER AUTHORITY: a client sends only a person's id. The job, the count, the distance and the pay are the server's.

	PERFORMANCE: one loop a second, a few comparisons a player; players with no job are skipped. News goes out at most
	every NEWS_SECONDS while a count moves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local GymQuestRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("GymQuestRemotes"))

local ServerFolder = script.Parent.Parent
local PlayerDataFolder = ServerFolder:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local ProfileOperations = require(PlayerDataFolder:WaitForChild("ProfileOperations"))
local GainNews = require(PlayerDataFolder:WaitForChild("GainNews"))
local QuestReset = require(PlayerDataFolder:WaitForChild("QuestReset"))
local TrainingStationService = require(ServerFolder:WaitForChild("Training"):WaitForChild("TrainingStationService"))
local CardioMachineService = require(script.Parent:WaitForChild("CardioMachineService"))
local BattlePassService = require(ServerFolder:WaitForChild("Economy"):WaitForChild("BattlePassService"))

local GymQuestService = {}

local MIN_SECONDS_BETWEEN_ASKS = 0.3
local NEWS_SECONDS = 3
local DAY = 86400

local started = false
local remotes: GymQuestRemotes.RemoteSet? = nil
local lastAsked: { [Player]: number } = {}
local lastNews: { [Player]: number } = {}
local lastSeen: { [Player]: string } = {} -- the last states sent, to notice what other systems counted

-- Which of their jobs a person offers a player today. A new player's from Riley is always the key cards: a walk across the gym,
-- done in a minute.
local function offerTo(player: Player, personId: string, now: number): number
	if personId == "FrontDesk" and TutorialConfig.lists(player:GetAttribute(TutorialConfig.TipsAttribute), "Quest") then
		return 1
	end
	local data = PlayerDataService.getData(player)
	return GymQuestConfig.offer(personId, player.UserId, now // DAY, data ~= nil and QuestReset.usedToday(data, now))
end

local function viewOf(player: Player): GymQuestRemotes.View?
	local data = PlayerDataService.getData(player)
	if data == nil then
		return nil
	end
	local now = os.time()
	local jobs, active, paid = ProfileOperations.getGymJobs(data, now)
	for id in pairs(GymQuestConfig.Jobs) do
		if jobs[id] == nil then
			jobs[id] = { job = offerTo(player, id, now), progress = 0, state = "Offer" }
		end
		local entry = jobs[id] :: any
		if entry.state ~= "Paid" then
			entry.gain = ProfileOperations.gymJobGain(data, id, entry.job)
		end
	end
	-- (the set quests stand among them; they do not count against the day)
	for id, entry in pairs(ProfileOperations.getSetQuests(data)) do
		jobs[id] = entry
	end
	local reset = QuestReset.state(data, now)
	if reset == "Open" and not StoreConfig.onSale(StoreConfig.Extras.QuestReset, player) then
		reset = "Soon"
	end
	return { jobs = jobs, active = active, paid = paid, resetIn = DAY - now % DAY, reset = reset,
		resetsWaiting = (data :: any).purchases.questResets }
end

-- The states in one line: when it changes, the client hears at once. What is counted in seconds (BY_SECONDS) is left out,
-- it goes every NEWS_SECONDS; a count that moves a whole one at a time (good lifts, a meet) is in it.
local BY_SECONDS = { Train = true, Cardio = true, Room = true }
local function statesOf(view: GymQuestRemotes.View): string
	local parts = { view.reset }
	for id, job in pairs(view.jobs) do
		local what = GymQuestConfig.job(id, job.job)
		local count = if what and not BY_SECONDS[what.kind] then string.format(" %d", job.progress) else ""
		table.insert(parts, id .. job.job .. job.state .. count)
		-- (a character's move won at the spin)
		for move, mine in pairs(job.has or {}) do
			if mine then
				table.insert(parts, move)
			end
		end
	end
	table.sort(parts)
	return table.concat(parts, " ")
end

local function tell(player: Player, view: GymQuestRemotes.View?)
	local set = remotes
	if set and view then
		lastNews[player] = os.clock()
		lastSeen[player] = statesOf(view)
		set.news:FireClient(player, view)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(player: Player, personId: string): boolean
	local gym = Workspace:FindFirstChild("StarterGym")
	local people = gym and gym:FindFirstChild("GymPeople")
	local figure = people and people:FindFirstChild(personId)
	local spot = figure and figure:FindFirstChild("HumanoidRootPart")
	local root = rootOf(player)
	return spot ~= nil and spot:IsA("BasePart") and root ~= nil
		and (root.Position - spot.Position).Magnitude <= GymQuestConfig.TalkStuds
end

local function mayAsk(player: Player): boolean
	local now = os.clock()
	if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
		return false
	end
	lastAsked[player] = now
	return true
end

-- The room (its name in GymQuestConfig) a point is in, or nil.
local function roomAt(rooms: Instance, names: { string }, point: Vector3): string?
	for _, name in ipairs(names) do
		local part = rooms:FindFirstChild("Room_" .. name)
		if part and part:IsA("BasePart") then
			local at = part.CFrame:PointToObjectSpace(point)
			local half = part.Size / 2
			if math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y + 3 and math.abs(at.Z) <= half.Z then
				return name
			end
		end
	end
	return nil
end

local function countSecond(player: Player, rooms: Instance?, names: { string })
	local data = PlayerDataService.getData(player)
	if data == nil then
		return
	end
	local jobs, active = ProfileOperations.getGymJobs(data, os.time())
	for id, entry in pairs(ProfileOperations.getSetQuests(data)) do
		jobs[id] = entry
		if entry.state == "Active" or entry.state == "Ready" then
			active += 1
		end
	end
	if active > 0 then
		local wants: { [string]: boolean } = {}
		for id, entry in pairs(jobs) do
			local job = if entry.state == "Active" then GymQuestConfig.job(id, entry.job) else nil
			if job then
				wants[job.kind] = true
			end
		end
		local lift = if wants.Train then TrainingStationService.trainingLift(player) else nil
		local machine = if wants.Cardio then CardioMachineService.ridingKind(player) else nil
		local root = if wants.Room then rootOf(player) else nil
		local room = if root and rooms then roomAt(rooms, names, root.Position) else nil
		if lift or machine or room then
			PlayerDataService.update(player, function(live)
				local now = os.time()
				if lift then
					ProfileOperations.addGymJobProgress(live, "Train", lift, 1, now)
				end
				if machine then
					ProfileOperations.addGymJobProgress(live, "Cardio", machine, 1, now)
				end
				if room then
					ProfileOperations.addGymJobProgress(live, "Room", room, 1, now)
				end
			end)
		end
		local view = viewOf(player)
		if view and (statesOf(view) ~= lastSeen[player]
			or ((lift or machine or room) and os.clock() - (lastNews[player] or 0) >= NEWS_SECONDS)) then
			tell(player, view)
		end
	elseif lastSeen[player] then
		-- (an admin's skip, a new day)
		local view = viewOf(player)
		if view and statesOf(view) ~= lastSeen[player] then
			tell(player, view)
		end
	end
end

function GymQuestService.start()
	if started then
		return
	end
	started = true
	local set = GymQuestRemotes.createOnServer(ReplicatedStorage)
	remotes = set

	set.get.OnServerInvoke = function(player: Player): any
		if not mayAsk(player) then
			return nil
		end
		local view = viewOf(player)
		if view then
			lastSeen[player] = statesOf(view)
		end
		return view
	end

	set.take.OnServerInvoke = function(player: Player, personId: any): any
		if not mayAsk(player) then
			return { outcome = "Busy" }
		end
		if typeof(personId) ~= "string" or (GymQuestConfig.Jobs[personId] == nil and GymQuestConfig.Lines[personId] == nil) then
			return { outcome = "Rejected" }
		elseif not near(player, personId) then
			return { outcome = "TooFar" }
		end
		local outcome = "Rejected"
		PlayerDataService.update(player, function(data)
			local now = os.time()
			if GymQuestConfig.Lines[personId] then
				outcome = ProfileOperations.takeSetQuest(data, personId)
				return
			end
			outcome = ProfileOperations.takeGymJob(data, personId, offerTo(player, personId, now), now)
		end)
		local view = viewOf(player)
		tell(player, view)
		return { outcome = outcome, view = view }
	end

	set.finish.OnServerInvoke = function(player: Player, personId: any): any
		if not mayAsk(player) then
			return { outcome = "Busy" }
		end
		local data = PlayerDataService.getData(player)
		if data == nil or typeof(personId) ~= "string" then
			return { outcome = "Rejected" }
		end
		if GymQuestConfig.Lines[personId] then
			if not near(player, personId) then
				return { outcome = "TooFar" }
			end
			local result = PlayerDataService.paySetQuest(player, personId)
			if result == "Paid" then
				BattlePassService.earn(player, { SetQuest = 1 })
			end
			local fresh = viewOf(player)
			tell(player, fresh)
			return { outcome = result or "Rejected", view = fresh }
		end
		local entry = ProfileOperations.getGymJobs(data, os.time())[personId]
		local job = if entry then GymQuestConfig.job(personId, entry.job) else nil
		if job == nil then
			return { outcome = "NotReady" }
		elseif not near(player, job.to or personId) then
			return { outcome = "TooFar" }
		end
		local outcome, paid = PlayerDataService.payGymJob(player, personId)
		if outcome == "Paid" and paid then
			PlayerDataService.did(player, "Quest") -- (a new player's step is a job done, not one taken: user 2026-12-28, TutorialService)
			BattlePassService.earn(player, { GymJob = 1 })
			local gain = paid.gain
			GainNews.send(player, "Quest", { if gain.kind == "Number" then GainNews.strength(gain.lift, gain.amount)
				else GainNews.technique(gain.stat, gain.lift, paid.before, paid.after) })
		end
		local view = viewOf(player)
		tell(player, view)
		return { outcome = outcome or "Rejected", view = view, gain = if paid then paid.gain else nil }
	end

	Players.PlayerRemoving:Connect(function(player)
		lastAsked[player] = nil
		lastNews[player] = nil
		lastSeen[player] = nil
	end)

	-- The rooms a job can ask for.
	local names: { string } = {}
	for _, jobs in pairs(GymQuestConfig.Jobs) do
		for _, job in ipairs(jobs) do
			if job.room and table.find(names, job.room) == nil then
				table.insert(names, job.room)
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local gym = Workspace:FindFirstChild("StarterGym")
			local rooms = gym and gym:FindFirstChild("Rooms")
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, problem = pcall(countSecond, player, rooms, names)
				if not ok then
					warn("[GymQuestService] " .. player.Name .. ": " .. tostring(problem))
				end
			end
		end
	end)
end

return GymQuestService
