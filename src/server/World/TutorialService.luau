--!strict
--[[
	TutorialService
	Server / World

	The first minutes of a brand-new player (TutorialConfig, GAME_DESIGN §52): the dream (World/TutorialDream), then the first
	day's steps, one after another. It owns which step they are on: saved with the player, shown to their screen as player
	attributes. It hears when a step was really done (training that paid, a crate opened, a meet finished, a meet meal eaten, a job
	taken), gives the Gym Owner's gift and moves on.

	The client can only ask to skip, answer the dream, and say that the stats or the chef's lesson were read (known on its
	screen only), or that the Gym Owner's Index was: taken in order, once each, those two only beside the man himself.

	FUNNEL: every step is one of Roblox's onboarding funnel steps, so the Creator Dashboard shows where new players leave.
	A skipped tutorial logs no more steps, but a "TutorialSkipped" event with the step it was skipped on.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))

local ServerFolder = script.Parent.Parent
local BodyRefreshService = require(ServerFolder:WaitForChild("Economy"):WaitForChild("BodyRefreshService"))
local DreamBody = require(ServerFolder:WaitForChild("Economy"):WaitForChild("DreamBody"))
local LifterBodyService = require(ServerFolder:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local InventoryService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("InventoryService"))
local ProfileOperations = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("ProfileOperations"))
local PlayerDataService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local TrainingStationService = require(ServerFolder:WaitForChild("Training"):WaitForChild("TrainingStationService"))
local TutorialDream = require(script.Parent:WaitForChild("TutorialDream"))

local TutorialService = {}

local CHECK_SECONDS = 1
local REQUEST_GAP_SECONDS = 0.2
-- The funnel: how far the dream got, then TutorialConfig.Steps.
local DREAM_FUNNEL = { ["The dream"] = 1, Squat = 2, Bench = 3, Deadlift = 4 }
local FUNNEL_BEFORE_STEPS = 4

local started = false
-- The step each player with a tutorial is on.
local stepOf: { [Player]: number } = {}
local lastRequest: { [Player]: number } = {}
local REPLAY_GAP_SECONDS = 30
local lastReplay: { [Player]: number } = {}

local function log(message: string, ...: any)
	print("[TutorialService] " .. string.format(message, ...))
end

local function funnel(player: Player, number: number, name: string)
	task.spawn(pcall, function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, number, name)
	end)
end

local complete: (Player, string) -> ()

-- Where they should go: the free rack nearest the door, until they hold one.
local function pointAtRack(player: Player)
	local held = TrainingStationService.rackOf(player)
	local rack = held or TrainingStationService.freeRackNear(TutorialConfig.Door)
	player:SetAttribute(TutorialConfig.RackAttribute, if rack then rack:GetPivot() else nil)
end

local function show(player: Player)
	local step = TutorialConfig.Steps[stepOf[player] or 0]
	if step == nil then
		player:SetAttribute(TutorialConfig.RackAttribute, nil)
	end
	player:SetAttribute(TutorialConfig.StepAttribute, if step then step.id else nil)
end

local function give(player: Player, gift: TutorialConfig.Gift)
	if gift.coins then
		PlayerDataService.addCoins(player, gift.coins, "First day")
	end
	if gift.crate then
		PlayerDataService.giveCrateItem(player, TutorialConfig.CrateId)
	end
	if gift.steak then
		PlayerDataService.giveFoodItem(player, gift.steak, "Steak")
	end
	if gift.meal then
		PlayerDataService.giveFoodItem(player, gift.meal, "Meal")
	end
	if gift.spins then
		PlayerDataService.addLuckSpins(player, gift.spins, false)
	end
	if gift.crate or gift.steak or gift.meal then
		InventoryService.changed(player)
	end
end

-- Whose front has no room to stand 6 studs away (the arrows found no way there: a wall, play test 2026-12-29).
local NEARER: { [string]: number } = { BikeRider = -4 }

-- The job step: to somebody with a job, then to whoever it is for or who pays for it. Told as a place, for people too far away
-- are not on the player's screen yet.
local function pointAtJob(player: Player)
	local data = PlayerDataService.getData(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local gym = Workspace:FindFirstChild("StarterGym")
	local people = gym and gym:FindFirstChild("GymPeople")
	if data == nil or people == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local function spotOf(personId: string): Vector3?
		if personId == "FrontDesk" then
			return TutorialConfig.FrontDeskAt
		end
		local figure = people:FindFirstChild(personId)
		local stands = figure and figure:FindFirstChild("HumanoidRootPart")
		return if stands and stands:IsA("BasePart") then stands.CFrame:PointToWorldSpace(Vector3.new(0, 0, NEARER[personId] or -6)) else nil
	end
	local jobs, active, paid = ProfileOperations.getGymJobs(data, os.time())
	if active == 0 and paid >= GymQuestConfig.MaxPaidPerDay then
		complete(player, "Quest") -- (a whole day of jobs done before the tutorial came to them: none is left)
		return
	end
	local goal: Vector3? = nil
	local least = math.huge
	for id, entry in pairs(jobs) do
		local job = if entry.state == "Ready" then GymQuestConfig.job(id, entry.job) else nil
		if job then
			goal = spotOf(job.to or id)
		end
	end
	if goal == nil and active == 0 then
		if jobs.FrontDesk == nil then
			goal = spotOf("FrontDesk")
		else
			for id in pairs(GymQuestConfig.Jobs) do
				local spot = if jobs[id] == nil then spotOf(id) else nil
				if spot then
					local apart = spot - root.Position
					local far = Vector2.new(apart.X, apart.Z).Magnitude + math.abs(apart.Y) * 6 -- (another floor is a long way)
					if far < least then
						goal, least = spot, far
					end
				end
			end
		end
	end
	player:SetAttribute(TutorialConfig.JobAttribute, goal)
end

-- The step is done: saved, its gift given, and on to the next. `expected` guards against a late answer for an earlier step.
function complete(player: Player, expected: string)
	local index = stepOf[player]
	local step = TutorialConfig.Steps[index or 0]
	if index == nil or step == nil or step.id ~= expected then
		return
	end
	local best = PlayerDataService.getTutorialBest(player) -- (each gift once ever, however often they play it: TutorialConfig.isPaid)
	local nextIndex = index + 1
	while TutorialConfig.Steps[nextIndex] and TutorialConfig.Steps[nextIndex].giftAt == "Start" and TutorialConfig.isPaid(nextIndex, best) do
		nextIndex += 1 -- (a replay: only about a gift they have had)
	end
	local following = TutorialConfig.Steps[nextIndex]
	-- (saved first: a step can never be paid twice)
	if not PlayerDataService.setTutorialStep(player, nextIndex, following == nil) then
		return
	end
	stepOf[player] = if following then nextIndex else nil
	if step.gift and step.giftAt == "Done" and not TutorialConfig.isPaid(index, best) then
		give(player, step.gift)
	end
	if following and following.gift and following.giftAt == "Start" then
		give(player, following.gift)
	end
	if best <= index then
		funnel(player, FUNNEL_BEFORE_STEPS + index, step.funnel) -- (new players only)
	end
	log("%s finished %s", player.Name, step.id)
	show(player)
end

local function skip(player: Player)
	local index = stepOf[player]
	local step = TutorialConfig.Steps[index or 0]
	if index == nil or step == nil or step.id == "Dream" or not PlayerDataService.setTutorialStep(player, index, true) then
		return
	end
	task.spawn(pcall, function()
		AnalyticsService:LogCustomEvent(player, "TutorialSkipped", index)
	end)
	log("%s skipped the tutorial at %s", player.Name, step.id)
	stepOf[player] = nil
	show(player)
end

local function onRequest(player: Player, request: unknown)
	local now = os.clock()
	if typeof(request) ~= "string" or now - (lastRequest[player] or -math.huge) < REQUEST_GAP_SECONDS then
		return
	end
	lastRequest[player] = now
	local Requests = TutorialConfig.Requests
	if request == Requests.Skip then
		skip(player)
	elseif request == Requests.OpenedStats then
		complete(player, "Stats")
	elseif request == Requests.MetChef then
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot).Position).Magnitude
			< TutorialConfig.ChefStuds + TutorialConfig.ChefSpareStuds then
			complete(player, "Chef")
		end
	elseif request == Requests.AskedOwner then
		local character = player.Character
		local root = character and character.PrimaryPart
		local coaches = Workspace:FindFirstChild("QuestCoaches")
		local owner = coaches and coaches:FindFirstChild("GymOwner")
		if root and owner and owner:IsA("Model") and (root.Position - owner:GetPivot().Position).Magnitude < TutorialConfig.OwnerStuds then
			complete(player, "Office")
		end
	elseif request == Requests.DreamNext then
		TutorialDream.next(player)
	elseif request == Requests.DreamSkip then
		TutorialDream.skip(player)
	elseif request == Requests.Replay then
		-- (not in a meet, not in a set or a scene: the dream takes them to its own hall)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player:GetAttribute("LocalMeetHall") == nil and TrainingStationService.rackOf(player) == nil and humanoid and humanoid.Health > 0
			and now - (lastReplay[player] or -math.huge) > REPLAY_GAP_SECONDS then
			if TutorialService.restart(player) then
				lastReplay[player] = now
			end
		end
	end
end

local DREAM_TRIES = 4

-- The dream, if that is where they are; then the first day. (No hall: the first day at once, in their own body.)
local function dreamThenDay(player: Player)
	if stepOf[player] ~= 1 then
		return
	end
	-- (whatever goes wrong in the dream, the first day still comes: user 2026-12-28, "sometimes they dont get the tutorial")
	local ran, woke, again
	for _ = 1, DREAM_TRIES do
		player:SetAttribute(TutorialConfig.DreamAttribute, "Coming")
		ran, woke, again = pcall(TutorialDream.run, player, function(how: string)
			if player:GetAttribute(TutorialConfig.AgainAttribute) == nil then
				funnel(player, DREAM_FUNNEL[how] or 1, how)
			end
		end)
		-- (a reset in the middle of it: it begins again, for only SKIP skips anything. User 2026-12-28)
		if not (ran and not woke and again) then
			break
		end
		log("%s has a new character: the dream begins again", player.Name)
		DreamBody.wake(player, true)
		player:SetAttribute(TutorialConfig.DreamAttribute, nil)
		task.wait(0.2)
	end
	if not ran then
		warn("[TutorialService] the dream broke off: " .. tostring(woke))
		TutorialDream.forget(player)
		woke = false
	end
	if player.Parent == nil then
		return
	end
	DreamBody.wake(player)
	player:SetAttribute(TutorialConfig.DreamAttribute, nil)
	if not woke then
		LifterBodyService.regrow(player)
	end
	-- (and they really are in it: nobody walks out of the dream in the champion's body)
	task.spawn(BodyRefreshService.settle, player)
	complete(player, "Dream")
end

local function begin(player: Player)
	-- (however long their save takes: given up on after a minute, a slow join had no tutorial at all)
	while PlayerDataService.waitForData(player, 60) == nil do
		if player.Parent == nil then
			return
		end
	end
	-- STUDIO TEST ONLY: with workspace ForceTutorial = true everyone who joins is new; a number: on that step.
	local force = if RunService:IsStudio() then Workspace:GetAttribute("ForceTutorial") else nil
	if force == true or typeof(force) == "number" then
		PlayerDataService.setTutorialStep(player, if typeof(force) == "number" then force else 1, false)
		if typeof(force) == "number" and force > 1 then
			LifterBodyService.regrow(player) -- (they came in as the dream's future self a moment ago)
		end
	end
	local step = PlayerDataService.getTutorialStep(player)
	if step == nil then
		return
	end
	-- (Studio has no saves: there everyone would be new at every Play. The admin panel's REPLAY TUTORIAL plays it there.)
	if RunService:IsStudio() and force == nil then
		PlayerDataService.setTutorialStep(player, step, true)
		task.spawn(BodyRefreshService.settle, player) -- (they came in as the dream's future self a moment ago)
		return
	end
	stepOf[player] = math.clamp(step, 1, #TutorialConfig.Steps)
	local best = PlayerDataService.getTutorialBest(player)
	player:SetAttribute(TutorialConfig.AgainAttribute, if best > step then best else nil) -- (they left in the middle of a replay)
	-- (saved at this step before the steps changed order on 2026-12-28, so never given its meals; or a Studio test)
	local now = TutorialConfig.Steps[stepOf[player]]
	if now.id == "Meal" and now.gift and not PlayerDataService.hasFood(player, "Meal") then
		give(player, now.gift)
	elseif now.id == "Crate" and now.gift and not PlayerDataService.hasCrateItem(player) then
		give(player, now.gift)
	end
	pointAtRack(player)
	show(player)
	log("%s is new here: step %d", player.Name, stepOf[player])
	dreamThenDay(player)
end

-- From the dream again (REPLAY TUTORIAL on the settings page, and the admin panel's). Every gift is still paid once ever.
function TutorialService.restart(player: Player): boolean
	-- (not while a dream is running, or still being set up)
	if TutorialDream.isDreaming(player) or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or not PlayerDataService.setTutorialStep(player, 1, false) then
		return false
	end
	stepOf[player] = 1
	local best = PlayerDataService.getTutorialBest(player)
	player:SetAttribute(TutorialConfig.AgainAttribute, if best > 1 then best else nil)
	DreamBody.wake(player, true)
	pointAtRack(player)
	show(player)
	task.spawn(function()
		player:SetAttribute(TutorialConfig.DreamAttribute, "Coming")
		LifterBodyService.regrow(player)
		dreamThenDay(player)
	end)
	return true
end

function TutorialService.start()
	if started then
		return
	end
	started = true
	local remote = Instance.new("RemoteEvent")
	remote.Name = TutorialConfig.RemoteName
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(onRequest)
	TutorialDream.start()

	TrainingStationService.setOnGain(function(player: Player)
		complete(player, "Train")
	end)
	PlayerDataService.onDid(complete) -- ("Crate", "Meal", "Meet", "Quest": the steps' own ids)
	-- STUDIO TEST ONLY: workspace TutorialDid = a step's id finishes that step for everyone on it (a meet takes ten minutes).
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("TutorialDid"):Connect(function()
			local id = Workspace:GetAttribute("TutorialDid")
			for player in pairs(table.clone(stepOf)) do
				complete(player, tostring(id))
			end
		end)
	end

	Players.PlayerAdded:Connect(begin)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(begin, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		stepOf[player], lastRequest[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for player, index in pairs(stepOf) do
				local id = TutorialConfig.Steps[index].id
				if player:GetAttribute(TutorialConfig.StepAttribute) ~= id then
					show(player)
				end
				if id == "Train" then
					pointAtRack(player)
				elseif id == "Quest" then
					pointAtJob(player)
				end
			end
		end
	end)
end

return TutorialService
