--!strict
--[[
	ShopService
	Server / Economy

	The Shop (GAME_DESIGN.md §35.12): gear crates bought with coins at the Shop's
	counter. Crates are the only way to get gear (user 2026-11-06); there is nothing
	else to buy, and what a player bought before stays theirs.

		- the counter point (tagged ShopConfig.CounterTag by RoomProps) gets a
		  "Browse the shop" prompt; holding it opens the client's menu
		- GetShop answers the player's coins (read only)
		- BuyCrate buys one crate (one per item: belt, wrist wraps, singlet, knee
		  sleeves) after checking the crate, that the player is at the counter
		  and has not asked too fast: the coins go and an unopened crate goes into the
		  Inventory (user 2026-11-29); the price is the server's
		- OpenCrateItem opens one of the player's unopened crates, anywhere: the roll is
		  the server's (from that crate, with their luck), and PlayerDataService uses the
		  crate up and adds the piece together
		- the gear models are copied into ReplicatedStorage for the menu's
		  previews (the templates live in ServerStorage)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local ShopRemotes = require(EconomyFolder:WaitForChild("ShopRemotes"))
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))

local PlayerDataFolder = script.Parent.Parent:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local RoomProps = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("RoomProps"))
local GameFunnels = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("GameFunnels"))
local LiftAttemptService = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))
local StationVisuals = require(script.Parent.Parent:WaitForChild("Training"):WaitForChild("StationVisuals"))

local ShopService = {}

local MIN_SECONDS_BETWEEN_ASKS = 0.4
-- Player attributes of somebody the coach doesn't send shopping now: the first day, a meet, the Mock Meet room.
local BUSY = { TutorialConfig.StepAttribute, TutorialConfig.TipAttribute, TutorialConfig.OfferAttribute, TutorialConfig.DreamAttribute, LocalMeetConfig.HallAttribute, "MockMeetSlot" }

local started = false
local lastAsked: { [Player]: number } = {}
-- The rarity an admin has set their own crates to give (AdminService), until they turn it off or leave.
local forcedRarity: { [Player]: string } = {}

local function root(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if part and part:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return part
	end
	return nil
end

-- Whether the player stands near any Shop counter point.
local function atCounter(player: Player): boolean
	local body = root(player)
	if body == nil then
		return false
	end
	for _, point in ipairs(CollectionService:GetTagged(ShopConfig.CounterTag)) do
		if point:IsA("BasePart") and (point.Position - body.Position).Magnitude <= ShopConfig.MaxBuyDistanceStuds then
			return true
		end
	end
	return false
end

local function tooFast(player: Player): boolean
	local now = os.clock()
	if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
		return true
	end
	lastAsked[player] = now
	return false
end

local function viewFor(player: Player): ShopRemotes.ShopView?
	local coins = PlayerDataService.getCoins(player)
	if coins == nil then
		return nil
	end
	return { coins = coins }
end

-- Buys one crate into the Inventory: the price is the server's; the client only asks.
local function buyCrate(player: Player, crateId: any): (boolean, string, ShopRemotes.ShopView?, string?)
	local crate = GearStats.crate(crateId)
	if crate == nil then
		return false, "The shop doesn't sell that crate.", nil, nil
	end
	if not atCounter(player) then
		return false, "Come to the shop counter to buy a crate.", nil, nil
	end
	local outcome, itemId = PlayerDataService.buyCrate(player, crate.id, crate.price)
	local view = viewFor(player)
	if outcome == "Bought" then
		GameFunnels.crateBought(player)
		return true, string.upper(crate.name) .. " is in your INVENTORY. Open it there!", view, itemId
	elseif outcome == "NotEnough" then
		return false, "Not enough coins yet. Earn them at official meets.", view, nil
	elseif outcome == "Full" then
		return false, "Your inventory is full. Use or open some items first.", view, nil
	end
	return false, "That crate couldn't be bought. Try again.", view, nil
end

-- Opens one of the player's unopened crates (from the Inventory, anywhere): the roll is the server's.
local crateRandom = Random.new()
local function lookName(look: string): string
	local item = ShopConfig.find(look)
	return if item then string.upper(item.name) else ""
end

local function openCrateItem(player: Player, itemId: any): (boolean, string, string?, GearStats.Piece?, string?, any?)
	if typeof(itemId) ~= "string" or #itemId > 20 then
		return false, "That crate isn't yours.", nil, nil, nil
	end
	local crateId = PlayerDataService.crateOfItem(player, itemId)
	if PlateDesignConfig.crate(crateId) then
		-- a season crate: ordinary gear from any of the coin crates, or one of its own things (luck changes nothing in it: its
		-- chances are the ones shown). Studio only: the workspace attribute StudioSeasonPick sets the roll, 0 to 1.
		local pick = if RunService:IsStudio() then Workspace:GetAttribute("StudioSeasonPick") else nil
		local prize, opened, full = PlayerDataService.openPlateCrate(player, itemId, if typeof(pick) == "number" then pick else crateRandom:NextNumber(),
			function(rarity: string)
				return GearStats.rollAny(crateRandom, rarity)
			end)
		if full then
			return false, string.format("Your gear is full (%d pieces). Scrap some first.", GearStatsConfig.MaxPieces), nil, nil, nil
		elseif prize == nil then
			return false, "That crate didn't open. Try again.", nil, nil, nil
		end
		local design = PlateDesignConfig.find(prize.design)
		if design and not prize.again then
			-- (its own screen plays the factory with it: the model is on its way before that starts)
			StationVisuals.fetchDesign(design)
			GearService.announceLegendary(player, PlateDesignConfig.fullName(design), "Mythic")
		elseif prize.piece and prize.piece.rarity == "Legendary" and GearStats.setOf(prize.piece.look) then
			GearService.announceLegendary(player, lookName(prize.piece.look))
		end
		return true, "Opened!", nil, nil, opened, prize
	end
	local crate = GearStats.crate(crateId)
	if crate == nil then
		return false, "That crate isn't yours.", nil, nil, nil
	end
	-- (the opener's luck from the cow's wheel moves the rarities' odds: GAME_DESIGN §40.7)
	-- Studio only: the workspace attribute StudioCrateRarity forces what comes out, to see every reveal.
	local forced: any = forcedRarity[player]
	if forced == nil and RunService:IsStudio() then
		forced = Workspace:GetAttribute("StudioCrateRarity")
	end
	local piece = GearStats.roll(crateRandom, crate, PlayerDataService.luckMultiplier(player), forced)
	local outcome, pieceId = PlayerDataService.openCrateItem(player, itemId, piece, GearStatsConfig.MaxPieces)
	if outcome == "Opened" then
		GameFunnels.crateOpened(player)
		if piece.rarity == "Legendary" and GearStats.setOf(piece.look) then
			GearService.announceLegendary(player, lookName(piece.look))
		end
		return true, GearStats.pieceName(piece) .. "!", pieceId, piece, crate.id
	elseif outcome == "Full" then
		return false, string.format("Your gear is full (%d pieces). Scrap some first.", GearStatsConfig.MaxPieces), nil, nil, nil
	elseif outcome == "Missing" then
		return false, "That crate isn't yours.", nil, nil, nil
	end
	return false, "That crate didn't open. Try again.", nil, nil, nil
end

local function setUpCounter(instance: Instance, remotes: ShopRemotes.RemoteSet)
	if not instance:IsA("BasePart") or instance:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse the shop"
	prompt.ObjectText = "Shop"
	prompt.HoldDuration = ShopConfig.PromptHoldSeconds
	prompt.MaxActivationDistance = ShopConfig.PromptDistanceStuds
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.RequiresLineOfSight = false
	prompt.Parent = instance
	prompt.Triggered:Connect(function(player)
		if root(player) then
			GameFunnels.shopOpened(player)
			remotes.open:FireClient(player)
		end
	end)
end

--[[
	Makes this player's crates give one rarity, or roll normally with nil. SERVER-ONLY: AdminService
	has checked the player is an admin. The roll's item and look stay random.
]]
function ShopService.setForcedRarity(player: Player, rarity: string?)
	forcedRarity[player] = rarity
end

function ShopService.getForcedRarity(player: Player): string?
	return forcedRarity[player]
end

-- Copies the crate into ReplicatedStorage once, for the menu's opening intro. Without it the menu goes straight to the reel.
local function shareCrate()
	if ReplicatedStorage:FindFirstChild(ShopRemotes.CRATE_MODEL_NAME) then
		return
	end
	local crate = RoomProps.propCopy("GearCrate", 1)
	if crate == nil then
		warn("[ShopService] no crate model: crates open straight to the reel")
		return
	end
	crate.Name = ShopRemotes.CRATE_MODEL_NAME
	crate.Parent = ReplicatedStorage
end

-- Copies the gear models into ReplicatedStorage once, for the menu's 3D previews.
local function sharePreviews()
	if ReplicatedStorage:FindFirstChild(ShopRemotes.PREVIEWS_NAME) then
		return
	end
	local templates = ServerStorage:FindFirstChild("PropTemplates")
	local gear = templates and templates:FindFirstChild(StarterGymConfig.ShopGearTemplate)
	if gear == nil then
		warn("[ShopService] no gear models: the Shop menu shows no previews")
		return
	end
	local copy = gear:Clone()
	copy.Name = ShopRemotes.PREVIEWS_NAME
	copy.Parent = ReplicatedStorage
end

function ShopService.start()
	if started then
		return
	end
	started = true
	local remotes = ShopRemotes.createOnServer(ReplicatedStorage)
	sharePreviews()
	task.spawn(shareCrate)
	remotes.get.OnServerInvoke = function(player: Player): ShopRemotes.ShopView?
		if tooFast(player) then
			return nil
		end
		return viewFor(player)
	end
	remotes.crate.OnServerInvoke = function(player: Player, crateId: any): (boolean, string, ShopRemotes.ShopView?, string?)
		if tooFast(player) then
			return false, "One moment...", nil, nil
		end
		return buyCrate(player, crateId)
	end
	remotes.openItem.OnServerInvoke = function(player: Player, itemId: any): (boolean, string, string?, GearStats.Piece?, string?, any?)
		if tooFast(player) then
			return false, "One moment...", nil, nil, nil
		end
		return openCrateItem(player, itemId)
	end
	-- Rich for the first time: the coach sends them here (CoinConfig.GearHint). Not in the first day, a meet or a lift: it waits
	-- until they walk about (client UI/GearHint then waits for a free screen).
	task.spawn(function()
		while true do
			task.wait(4)
			for _, player in ipairs(Players:GetPlayers()) do
				local free = player:GetAttribute(CoinConfig.GearHint.Attribute) == nil and player.Character ~= nil
					and not LiftAttemptService.isAttemptActive(player)
				for _, name in ipairs(BUSY) do
					free = free and player:GetAttribute(name) == nil
				end
				if free and PlayerDataService.tellGearHint(player) then
					player:SetAttribute(CoinConfig.GearHint.Attribute, true)
				end
			end
		end
	end)
	-- Studio only: the workspace attribute StudioStartingCoins gives every joining player that many coins, to test the
	-- Shop without earning them. Studio saves nothing, and this never runs in a live game.
	if RunService:IsStudio() then
		local function giveTestCoins(player: Player)
			local amount = Workspace:GetAttribute("StudioStartingCoins")
			if typeof(amount) == "number" and amount > 0 and PlayerDataService.waitForData(player, 60) then
				PlayerDataService.addCoins(player, amount, "Studio test coins")
			end
		end
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(giveTestCoins, player)
		end
		Players.PlayerAdded:Connect(giveTestCoins)
	end
	for _, point in ipairs(CollectionService:GetTagged(ShopConfig.CounterTag)) do
		setUpCounter(point, remotes)
	end
	CollectionService:GetInstanceAddedSignal(ShopConfig.CounterTag):Connect(function(point)
		setUpCounter(point, remotes)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAsked[player] = nil
		forcedRarity[player] = nil
	end)
end

return ShopService
