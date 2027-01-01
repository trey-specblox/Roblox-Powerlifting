--!strict
--[[
	TutorialService
	Server / World

	The first minutes of a brand-new player (TutorialConfig, GAME_DESIGN §52): the dream (World/TutorialDream), then their first
	meet. After it the TIPS: it picks what the Gym Owner brings up next (`due`: one at a time, TipGap apart, never in a meet), the
	player says SHOW ME or leaves it. Steps and tips are saved with the player and shown to their screen as player attributes. It
	hears when a thing was really done (training that paid, a crate opened, a meet finished, a meet meal eaten, a job done), whether
	he had brought it up or not, and gives his gift for it, once ever.

	The client can only ask to skip, answer the dream and an offer that is really up, and say that the stats or the chef's lesson
	were read (known on its screen only), or that the Gym Owner's Index was: those two only beside the man himself.

	FUNNEL: every step is one of Roblox's onboarding funnel steps, so the Creator Dashboard shows where new players leave.
	A skipped tutorial logs no more steps, but a "TutorialSkipped" event with the step it was skipped on.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local LocalRoomConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalRoomConfig"))
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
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

local started = false
-- The step each player with a tutorial is on.
local stepOf: { [Player]: number } = {}
local lastRequest: { [Player]: number } = {}
-- Whoever still has tips to come: when the next may be brought up, the one that is up, the one they said SHOW ME to.
type Tipping = { nextAt: number, offer: string?, now: string? }
local tipping: { [Player]: Tipping } = {}
local remote: RemoteEvent? = nil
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
local finish: (Player, string) -> ()

-- Where they should go: the free rack nearest the door, until they hold one.
local function pointAtRack(player: Player)
	local held = TrainingStationService.rackOf(player)
	local rack = held or TrainingStationService.freeRackNear(TutorialConfig.Door)
	player:SetAttribute(TutorialConfig.RackAttribute, if rack then rack:GetPivot() else nil)
end

local function show(player: Player)
	local step = TutorialConfig.Steps[stepOf[player] or 0]
	local tips = tipping[player]
	if step == nil and not (tips and tips.now == "Train") then
		player:SetAttribute(TutorialConfig.RackAttribute, nil)
	end
	local saved = PlayerDataService.getTutorial(player)
	local open, paid = {}, {}
	for _, tip in ipairs(TutorialConfig.Tips) do
		local had = if saved then saved.tips[tip.id] else nil
		if tips and not (had and had.done) then
			table.insert(open, tip.id)
		end
		if had and had.paid then
			table.insert(paid, tip.id)
		end
	end
	if tips and #open == 0 then
		tips.offer, tips.now = nil, nil
		tipping[player] = nil
	end
	player:SetAttribute(TutorialConfig.PaidAttribute, if #paid > 0 then table.concat(paid, ",") else nil)
	player:SetAttribute(TutorialConfig.TipsAttribute, if #open > 0 then table.concat(open, ",") else nil)
	player:SetAttribute(TutorialConfig.StepAttribute, if step then step.id else nil)
	player:SetAttribute(TutorialConfig.MissedAttribute, if saved and saved.missed then true else nil)
	player:SetAttribute(TutorialConfig.TipAttribute, if tips then tips.now else nil)
	player:SetAttribute(TutorialConfig.OfferAttribute, if tips and step == nil and tips.now == nil then tips.offer else nil)
end

-- Tells their screen what was done, and whether its gift came with it (UI/Tutorial shows both when it has the screen).
local function tell(player: Player, done: string, gift: boolean)
	if remote then
		remote:FireClient(player, { done = done, gift = gift })
	end
end

local function tipEvent(player: Player, what: string, id: string)
	task.spawn(pcall, function()
		AnalyticsService:LogCustomEvent(player, what, 1, { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = id })
	end)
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
		finish(player, "Quest") -- (a whole day of jobs done before the tutorial came to them: none is left)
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
	local following = TutorialConfig.Steps[index + 1]
	-- (saved first: a step can never be paid twice)
	if not PlayerDataService.setTutorialStep(player, index + 1, following == nil) then
		return
	end
	stepOf[player] = if following then index + 1 else nil
	local pays = step.gift ~= nil and not TutorialConfig.isPaid(index, best)
	if pays then
		give(player, step.gift :: TutorialConfig.Gift)
	end
	if best <= index then
		funnel(player, TutorialConfig.Funnel[step.id], step.funnel) -- (new players only)
	end
	log("%s finished %s", player.Name, step.id)
	if following == nil and tipping[player] then
		tipping[player].nextAt = os.clock() + TutorialConfig.FirstTipAfter
	end
	show(player)
	tell(player, step.id, pays)
end

-- A tip's thing was done, whether he had brought it up or not.
function finish(player: Player, id: string)
	local tips = tipping[player]
	local tip = TutorialConfig.find(id) :: TutorialConfig.Tip?
	local saved = PlayerDataService.getTutorial(player)
	-- (not a step: its own gift came with it)
	if tips == nil or tip == nil or TutorialConfig.indexOf(id) or saved == nil or stepOf[player] == 1 then
		return
	end
	local had = saved.tips[id]
	if had and had.done then
		return
	end
	-- (a crate they bought themselves: his free one is still to come)
	if tip.giftAt == "Start" and not (had and had.paid) then
		return
	end
	local pays = tip.gift ~= nil and tip.giftAt == "Done" and not (had and had.paid)
	if not PlayerDataService.changeTip(player, id, function(_, one)
		one.done = true
		one.paid = one.paid or pays
	end) then
		return
	end
	if pays then
		give(player, tip.gift :: TutorialConfig.Gift)
	end
	if tips.now == id then
		tips.now = nil
	end
	if tips.offer == id then
		tips.offer = nil
	end
	-- (the chef's food is in their hands: eating it comes right after him)
	tips.nextAt = if id == "Chef" then os.clock() + TutorialConfig.FirstTipAfter / 2 else math.max(tips.nextAt, os.clock() + TutorialConfig.TipGap)
	log("%s: tip %s done", player.Name, id)
	tipEvent(player, "TipDone", id)
	show(player)
	tell(player, id, pays)
end

-- In a meet, in its room, in the dream: nothing is brought up.
local function busy(player: Player): boolean
	return stepOf[player] ~= nil or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil
		or player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil or player:GetAttribute(LocalMeetConfig.HallAttribute) ~= nil
		or player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil or player:GetAttribute(MockMeetConfig.SlotAttribute) ~= nil
end

-- WHAT FITS NOW, the most fitting first (TutorialConfig.Tips' own order).
local DUE: { [string]: (player: Player, saved: any) -> boolean } = {
	Chef = function(_, saved)
		return saved.meets >= 1
	end,
	Crate = function(player, saved)
		local had = saved.tips.Crate
		return if had and had.paid then PlayerDataService.hasCrateItem(player) else (PlayerDataService.getCoins(player) or 0) >= TutorialConfig.CrateCoins
	end,
	Meal = function(player, saved)
		return saved.meets >= 1 and PlayerDataService.hasFood(player, "Meal")
	end,
	Train = function(_, saved)
		return saved.missed or saved.meets >= 2
	end,
	Quest = function(_, saved)
		return saved.meets >= 2
	end,
	Office = function(_, saved)
		return saved.meets >= 3
	end,
}
local function due(player: Player): string?
	local saved = PlayerDataService.getTutorial(player)
	if saved == nil then
		return nil
	end
	for _, tip in ipairs(TutorialConfig.Tips) do
		local had = saved.tips[tip.id]
		local fits = DUE[tip.id]
		if fits and not (had and (had.done or had.told >= TutorialConfig.OffersMost or (had.told > 0 and had.at >= saved.meets))) and fits(player, saved) then
			return tip.id
		end
	end
	return nil
end

-- They left it (the X, or it stood there long enough), before or after SHOW ME: once more after a later meet.
local function later(player: Player)
	local tips = tipping[player]
	local id = tips and (tips.now or tips.offer)
	if tips == nil or id == nil then
		return
	end
	PlayerDataService.changeTip(player, id, function(tutorial, one)
		one.told += 1
		one.at = tutorial.meets
	end)
	tips.now, tips.offer = nil, nil
	tips.nextAt = os.clock() + TutorialConfig.TipGap
	tipEvent(player, "TipLeft", id)
	show(player)
end

-- SHOW ME: what it needs is given now.
local function showMe(player: Player)
	local tips = tipping[player]
	local id = tips and tips.offer
	local tip = TutorialConfig.find(id) :: TutorialConfig.Tip?
	if tips == nil or id == nil or tip == nil or stepOf[player] then
		return
	end
	local saved = PlayerDataService.getTutorial(player)
	local had = if saved then saved.tips[id] else nil
	local pays = tip.gift ~= nil and tip.giftAt == "Start" and not (had and had.paid)
	if pays then
		if not PlayerDataService.changeTip(player, id, function(_, one)
			one.paid = true
		end) then
			return
		end
		give(player, tip.gift :: TutorialConfig.Gift)
	end
	tips.offer, tips.now = nil, id
	if id == "Train" then
		pointAtRack(player)
	elseif id == "Quest" then
		pointAtJob(player)
	end
	tipEvent(player, "TipShown", id)
	show(player)
	if pays and remote then
		remote:FireClient(player, { given = id })
	end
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
	if tipping[player] then
		tipping[player].nextAt = os.clock() + TutorialConfig.TipGap
	end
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
		finish(player, "Stats")
	elseif request == Requests.ReadWeight then
		finish(player, "Weight")
	elseif request == Requests.ShowMe then
		showMe(player)
	elseif request == Requests.Later then
		later(player)
	elseif request == Requests.MetChef then
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot).Position).Magnitude
			< TutorialConfig.ChefStuds + TutorialConfig.ChefSpareStuds then
			finish(player, "Chef")
		end
	elseif request == Requests.AskedOwner then
		local character = player.Character
		local root = character and character.PrimaryPart
		local coaches = Workspace:FindFirstChild("QuestCoaches")
		local owner = coaches and coaches:FindFirstChild("GymOwner")
		if root and owner and owner:IsA("Model") and (root.Position - owner:GetPivot().Position).Magnitude < TutorialConfig.OwnerStuds then
			finish(player, "Office")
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
	-- STUDIO TEST ONLY: with workspace ForceTutorial = true everyone who joins is new; a number: on that step (one past the last:
	-- through with the steps, every tip still to come).
	local force = if RunService:IsStudio() then Workspace:GetAttribute("ForceTutorial") else nil
	if force == true or typeof(force) == "number" then
		PlayerDataService.setTutorialStep(player, if typeof(force) == "number" then force else 1, typeof(force) == "number" and force > #TutorialConfig.Steps)
		if typeof(force) == "number" and force > 1 then
			LifterBodyService.regrow(player) -- (they came in as the dream's future self a moment ago)
		end
	end
	local step = PlayerDataService.getTutorialStep(player)
	-- (Studio has no saves: there everyone would be new at every Play. The admin panel's REPLAY TUTORIAL plays it there.)
	if RunService:IsStudio() and force == nil then
		if step then
			PlayerDataService.setTutorialStep(player, step, true)
			task.spawn(BodyRefreshService.settle, player) -- (they came in as the dream's future self a moment ago)
		end
		return
	end
	tipping[player] = { nextAt = os.clock() + TutorialConfig.TipGap / 3 } -- (gone again in `show` when none is left)
	if step == nil then
		show(player)
		return
	end
	stepOf[player] = math.clamp(step, 1, #TutorialConfig.Steps)
	local best = PlayerDataService.getTutorialBest(player)
	player:SetAttribute(TutorialConfig.AgainAttribute, if best > step then best else nil) -- (they left in the middle of a replay)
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
	-- (every tip once more; what was paid stays paid)
	for _, tip in ipairs(TutorialConfig.Tips) do
		PlayerDataService.changeTip(player, tip.id, function(tutorial, one)
			one.told, one.at, one.done = 0, 0, false
			tutorial.meets, tutorial.missed = 0, false
			-- (only about a gift they have had)
			if tip.giftAt == "Start" and one.paid then
				one.done = true
			end
		end)
	end
	tipping[player] = { nextAt = math.huge }
	DreamBody.wake(player, true)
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
	local made = Instance.new("RemoteEvent")
	made.Name = TutorialConfig.RemoteName
	made.Parent = ReplicatedStorage
	made.OnServerEvent:Connect(onRequest)
	remote = made
	TutorialDream.start()

	TrainingStationService.setOnGain(function(player: Player)
		finish(player, "Train")
	end)
	-- ("Crate", "Meal", "Meet", "Quest": the steps' and the tips' own ids; "Miss": a lift missed in a meet)
	local function did(player: Player, what: string)
		local saved = PlayerDataService.getTutorial(player)
		if tipping[player] and saved and (what == "Meet" or (what == "Miss" and not saved.missed)) then
			PlayerDataService.changeTip(player, "Train", function(tutorial)
				if what == "Meet" then
					tutorial.meets += 1
				else
					tutorial.missed = true
				end
			end)
		end
		complete(player, what)
		finish(player, what)
	end
	PlayerDataService.onDid(did)
	-- STUDIO TEST ONLY: workspace TutorialDid = a step's id finishes that step for everyone on it (a meet takes ten minutes).
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("TutorialDid"):Connect(function()
			local id = Workspace:GetAttribute("TutorialDid")
			for _, player in ipairs(Players:GetPlayers()) do
				did(player, tostring(id))
			end
		end)
	end

	Players.PlayerAdded:Connect(begin)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(begin, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		stepOf[player], lastRequest[player], tipping[player] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for player, index in pairs(table.clone(stepOf)) do
				local id = TutorialConfig.Steps[index].id
				if player:GetAttribute(TutorialConfig.StepAttribute) ~= id then
					show(player)
				end
				-- (out of the hall and its room after their first meet)
				if id == "Back" and player:GetAttribute(LocalMeetConfig.HallAttribute) == nil and player:GetAttribute(LocalRoomConfig.InRoomAttribute) == nil then
					complete(player, "Back")
				end
			end
			for player, tips in pairs(table.clone(tipping)) do
				if tips.now == "Train" then
					pointAtRack(player)
				elseif tips.now == "Quest" then
					pointAtJob(player)
				elseif tips.now == nil and tips.offer == nil and os.clock() > tips.nextAt and not busy(player) then
					local id = due(player)
					if id then
						tips.offer = id
						log("%s: brings up %s", player.Name, id)
						show(player)
					end
				end
			end
		end
	end)
end

return TutorialService
