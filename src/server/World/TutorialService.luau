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
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))

local ServerFolder = script.Parent.Parent
local DreamBody = require(ServerFolder:WaitForChild("Economy"):WaitForChild("DreamBody"))
local LifterBodyService = require(ServerFolder:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local InventoryService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("InventoryService"))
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

local function log(message: string, ...: any)
	print("[TutorialService] " .. string.format(message, ...))
end

local function funnel(player: Player, number: number, name: string)
	task.spawn(pcall, function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, number, name)
	end)
end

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

-- The step is done: saved, its gift given, and on to the next. `expected` guards against a late answer for an earlier step.
local function complete(player: Player, expected: string)
	local index = stepOf[player]
	local step = TutorialConfig.Steps[index or 0]
	if index == nil or step == nil or step.id ~= expected then
		return
	end
	local following = TutorialConfig.Steps[index + 1]
	-- (saved first: a step can never be paid twice)
	if not PlayerDataService.setTutorialStep(player, index + 1, following == nil) then
		return
	end
	stepOf[player] = if following then index + 1 else nil
	if step.gift and step.giftAt == "Done" then
		give(player, step.gift)
	end
	if following and following.gift and following.giftAt == "Start" then
		give(player, following.gift)
	end
	funnel(player, FUNNEL_BEFORE_STEPS + index, step.funnel)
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
	end
end

-- The dream, if that is where they are; then the first day. (No hall: the first day at once, in their own body.)
local function dreamThenDay(player: Player)
	if stepOf[player] ~= 1 then
		return
	end
	player:SetAttribute(TutorialConfig.DreamAttribute, "Coming")
	local woke = TutorialDream.run(player, function(how: string)
		funnel(player, DREAM_FUNNEL[how] or 1, how)
	end)
	if player.Parent == nil then
		return
	end
	DreamBody.wake(player)
	player:SetAttribute(TutorialConfig.DreamAttribute, nil)
	if not woke then
		LifterBodyService.regrow(player)
	end
	complete(player, "Dream")
end

local function begin(player: Player)
	if PlayerDataService.waitForData(player, 60) == nil then
		return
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
		return
	end
	stepOf[player] = math.clamp(step, 1, #TutorialConfig.Steps)
	-- (saved at this step before the steps changed order on 2026-12-28, so never given its meals; or a Studio test)
	local now = TutorialConfig.Steps[stepOf[player]]
	if now.id == "Meal" and now.gift and not PlayerDataService.hasFood(player, "Meal") then
		give(player, now.gift)
	end
	pointAtRack(player)
	show(player)
	log("%s is new here: step %d", player.Name, stepOf[player])
	dreamThenDay(player)
end

-- From the dream again (the admin panel's REPLAY TUTORIAL). The gifts are given again: only an admin's own test.
function TutorialService.restart(player: Player): boolean
	-- (not while a dream is running, or still being set up)
	if TutorialDream.isDreaming(player) or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or not PlayerDataService.setTutorialStep(player, 1, false) then
		return false
	end
	stepOf[player] = 1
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
				if id == "Train" then
					pointAtRack(player)
				end
			end
		end
	end)
end

return TutorialService
