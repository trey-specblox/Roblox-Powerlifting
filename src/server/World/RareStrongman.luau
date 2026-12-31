--!strict
--[[
	RareStrongman
	Server / World

	The rare strongman on the beach and his Stat Gain Boosters (user's design: RareStrongmanConfig's header; GAME_DESIGN
	§40.1 and §45).

	HE COMES: at a SpawnChance roll at every full hour of the clock (10%), or when an admin presses
	SPAWN STRONGMAN (or, in Studio, the workspace attribute StudioStrongmanSpawn is set). He appears doing the Hercules
	Hold on his own bigger rig (HerculesHold.setNpcHolder: the columns rise, the chains run to his fists), straining
	(the hold's breathing loop). Owners of the STRONGMAN ALERT game pass (StoreConfig, user 2026-12-28) get the news with a GO
	button (the hidden StrongmanBeach teleport spot, tagged StrongmanArrive in front of his rig); everyone does while the
	pass isn't for sale yet. His stock is half the players in the server as he arrives (at least 1),
	boosters in total. After StaySeconds the columns fall, he lets go and he is gone.

	BUYING: the client only says which booster, how long and how many. The server checks he is here, that the player
	stands within TalkDistance of him, the stock, the price (RareStrongmanConfig, its own) and the coins
	(PlayerDataService.buyBoosters). Boosters go into the inventory unused; players use them from there.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RareStrongmanConfig = require(Shared:WaitForChild("Config"):WaitForChild("RareStrongmanConfig"))
local HerculesHoldConfig = require(Shared:WaitForChild("Config"):WaitForChild("HerculesHoldConfig"))
local RareStrongmanRemotes = require(Shared:WaitForChild("World"):WaitForChild("RareStrongmanRemotes"))

local ServerRoot = script.Parent.Parent
local HerculesHold = require(script.Parent:WaitForChild("HerculesHold"))
local PlayerDataService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local InventoryService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("InventoryService"))
local ComputerLifters = require(ServerRoot:WaitForChild("Meet"):WaitForChild("ComputerLifters"))
local PassService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("PassService"))
local AdminService = require(ServerRoot:WaitForChild("Admin"):WaitForChild("AdminService"))

local Cfg = RareStrongmanConfig
local M = HerculesHoldConfig.Model

local RareStrongman = {}

local remotes: RareStrongmanRemotes.RemoteSet
local body: Model? = nil
local holdTrack: AnimationTrack? = nil
local strain: Sound? = nil
local arrive: BasePart? = nil
local stock = 0
local leavesAt = 0
local visit = 0
local lastAsk: { [Player]: number } = {}

local function present(): boolean
	return body ~= nil and body.Parent ~= nil
end

local function bagView(player: Player): RareStrongmanRemotes.BagView
	local boosters = {}
	for _, b in ipairs(Cfg.Boosters) do
		local prices = {}
		for minutes, price in pairs(b.prices) do
			prices[tostring(minutes)] = price -- (string keys: a remote drops mixed-up number keys)
		end
		table.insert(boosters, { id = b.id, name = b.name, percent = b.percent, prices = prices })
	end
	return {
		stock = stock,
		coins = PlayerDataService.getCoins(player) or 0,
		leavesAt = leavesAt,
		boosters = boosters,
		durations = Cfg.Durations,
	}
end

local function tooSoon(player: Player): boolean
	local now = os.clock()
	if lastAsk[player] and now - lastAsk[player] < 0.25 then
		return true
	end
	lastAsk[player] = now
	return false
end

local function nearHim(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local his = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or his == nil then
		return false
	end
	return (root.Position - his.Position).Magnitude <= Cfg.TalkDistance + 4 -- (a little slack for lag)
end

-- Whether they stand by him while he is here (TITAN FUEL is only sold there: StoreService).
function RareStrongman.isNear(player: Player): boolean
	return present() and nearHim(player)
end

-- Whether this player gets the news and its GO button. May yield (it asks Roblox).
function RareStrongman.alerts(player: Player): boolean
	return not PassService.onSale("StrongmanAlert", player) or PassService.owns(player, "StrongmanAlert")
end

local function tellHeIsHere(player: Player)
	local mine = visit
	if RareStrongman.alerts(player) and present() and visit == mine and player.Parent == Players then
		remotes.arrived:FireClient(player, { stock = stock, leavesAt = leavesAt })
	end
end

local function playAnimation(model: Model, id: string, looped: boolean): AnimationTrack?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid))
	if animator == nil then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok or track == nil then
		return nil
	end
	track.Looped = looped
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0.3)
	return track
end

local function leave(myVisit: number)
	if visit ~= myVisit or not present() then
		return
	end
	local model = body :: Model
	HerculesHold.setNpcHolder(nil) -- the columns fall
	if holdTrack then
		holdTrack:Stop(0.1)
	end
	playAnimation(model, HerculesHoldConfig.Animations.Drop, false)
	if strain then
		strain:Stop()
	end
	stock = 0
	leavesAt = 0
	remotes.left:FireAllClients()
	print("[RareStrongman] he left the beach")
	task.delay(2, function()
		if body == model then
			body = nil
			ComputerLifters.removeBody(model)
			if model.Parent then
				model:Destroy()
			end
		end
	end)
end

-- Brings him to the beach now. Returns whether he came and what to tell an admin.
function RareStrongman.spawn(): (boolean, string)
	if present() then
		return false, "He's already on the beach."
	end
	local rig, rigCF, scale = HerculesHold.npcRig()
	if rig == nil or rigCF == nil then
		return false, "The strongman beach isn't built."
	end
	local spot = rigCF * CFrame.new(0, M.deckHeight * scale + HerculesHoldConfig.StandUp, 0)
	local made = ComputerLifters.spawnBody({
		name = Cfg.DisplayName,
		classLabel = "120+",
		bodyweightKg = 150,
		competitionNumber = { Squat = 380, Bench = 250, Deadlift = 420 },
	}, spot, Random.new(), true) -- (his cartoon body: the column hold is made for it)
	if made == nil then
		return false, "Roblox couldn't make his body; try again."
	end
	local model = made :: Model
	model.Name = "RareStrongman"
	model.Parent = rig
	-- (his stand-about idle off: he is holding the columns)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			track:Stop(0)
		end
	end
	holdTrack = playAnimation(model, HerculesHoldConfig.Animations.Hold, true)
	body = model
	visit += 1
	local myVisit = visit
	HerculesHold.setNpcHolder(model)

	-- Talk to him.
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "StrongmanTalk"
		prompt.ActionText = "Talk"
		prompt.ObjectText = Cfg.DisplayName
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.25
		prompt.MaxActivationDistance = Cfg.TalkDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = root
		local breath = Instance.new("Sound")
		breath.Name = "Strain"
		breath.SoundId = HerculesHoldConfig.Sounds.Strain.id
		breath.Volume = HerculesHoldConfig.Sounds.Strain.volume
		breath.Looped = true
		breath.RollOffMode = Enum.RollOffMode.InverseTapered
		breath.RollOffMinDistance = 10
		breath.RollOffMaxDistance = 80
		breath.Parent = root
		breath:Play()
		strain = breath
	end

	-- Where the news's GO button lands you: in front of his rig, facing him.
	if arrive == nil then
		local part = Instance.new("Part")
		part.Name = "StrongmanArrive"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 1)
		local front = rigCF * CFrame.new(0, 0, -13 * scale) -- (in the gap between the two rigs)
		part.CFrame = CFrame.lookAt(front.Position + Vector3.new(0, 3, 0), rigCF.Position + Vector3.new(0, 3, 0))
		part.Parent = rig.Parent
		CollectionService:AddTag(part, "StrongmanArrive")
		arrive = part
	end

	stock = Cfg.stockFor(#Players:GetPlayers())
	leavesAt = Workspace:GetServerTimeNow() + Cfg.StaySeconds
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(tellHeIsHere, player)
	end
	print(string.format("[RareStrongman] he is on the beach: %d boosters in his bag, for %d s", stock, Cfg.StaySeconds))
	task.delay(Cfg.StaySeconds, function()
		leave(myVisit)
	end)
	return true, string.format("He's on the beach for %d minutes with %d boosters.", Cfg.StaySeconds // 60, stock)
end

local function buy(player: Player, size: any, minutes: any, qty: any): (boolean, string, RareStrongmanRemotes.BagView?)
	if tooSoon(player) then
		return false, "One at a time.", nil
	end
	if not present() then
		return false, "He's gone.", nil
	end
	if typeof(size) ~= "string" or Cfg.booster(size) == nil or not Cfg.isDuration(minutes) then
		return false, "That isn't in his bag.", bagView(player)
	end
	if typeof(qty) ~= "number" or qty ~= qty or qty < 1 or qty ~= math.floor(qty) or qty > Cfg.MaxPerPurchase then
		return false, "Pick how many.", bagView(player)
	end
	if not nearHim(player) then
		return false, "Walk up to him first.", bagView(player)
	end
	if stock < 1 then
		return false, "His bag is empty.", bagView(player)
	end
	if qty > stock then
		return false, string.format("He only has %d left.", stock), bagView(player)
	end
	local each = Cfg.price(size, minutes) :: number
	local total = each * qty
	local outcome = PlayerDataService.buyBoosters(player, size, minutes, qty, total)
	if outcome == "Bought" then
		stock -= qty
		remotes.stock:FireAllClients(stock)
		InventoryService.changed(player)
		return true, string.format("%d in your inventory. Drink them from INVENTORY > BOOSTS.", qty), bagView(player)
	elseif outcome == "NotEnough" then
		return false, "Not enough coins.", bagView(player)
	elseif outcome == "Full" then
		return false, "Your inventory is full.", bagView(player)
	end
	return false, "That didn't go through. Try again.", bagView(player)
end

function RareStrongman.start()
	remotes = RareStrongmanRemotes.createOnServer(ReplicatedStorage)
	remotes.getBag.OnServerInvoke = function(player: Player): any
		if not present() then
			return nil
		end
		return bagView(player)
	end
	remotes.buy.OnServerInvoke = function(player: Player, size: any, minutes: any, qty: any): any
		local ok, okBuy, message, view = pcall(buy, player, size, minutes, qty)
		if not ok then
			warn("[RareStrongman] buy failed: " .. tostring(okBuy))
			return false, "That didn't go through. Try again.", nil
		end
		return okBuy, message, view
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
	-- (he is already here: whoever buys the alert now, or joins with it, hears it at once)
	PassService.changed(function(player, key)
		if key == "StrongmanAlert" and present() then
			tellHeIsHere(player)
		end
	end)
	AdminService.setStrongmanSpawner(RareStrongman.spawn)

	-- Studio test switch: set the workspace attribute StudioStrongmanSpawn to true to bring him now.
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("StudioStrongmanSpawn"):Connect(function()
			if Workspace:GetAttribute("StudioStrongmanSpawn") == true then
				Workspace:SetAttribute("StudioStrongmanSpawn", nil)
				print("[RareStrongman] Studio spawn: " .. select(2, RareStrongman.spawn()))
			end
		end)
	end

	-- The hourly roll.
	task.spawn(function()
		local every = if RunService:IsStudio() then Cfg.StudioRollEverySeconds else Cfg.RollEverySeconds
		local chance = if RunService:IsStudio() then Cfg.StudioSpawnChance else Cfg.SpawnChance
		local random = Random.new()
		while true do
			-- (to the next full hour of the clock, and a little after, so a wait that ends early can't roll twice)
			task.wait(every - Workspace:GetServerTimeNow() % every + 1)
			if not present() and random:NextNumber() < chance then
				RareStrongman.spawn()
			end
		end
	end)
end

return RareStrongman
