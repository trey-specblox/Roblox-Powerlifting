--!strict
--[[
	AdminSets
	Server / Admin

	The admin panel's GO TO and SETS pages (user 2026-12-24, to test on a phone in the live game: "add a teleport button for
	me, just everything i need ... it should have a thing for every customization"). AdminService checks the account before
	anything here runs, and every value comes from a client, so each is checked against the game's own lists:

		goTo       in front of anyone in the gym (GymPeopleConfig, the coaches, Hype Man) or a place with a prompt
		wearSet    gives the pieces of a gear set the admin does not own yet, and puts them on
		wearLook   the same for one shop look
		useMove    a walk-out, celebration or fail: owned, and on all three attempts
		playMove   plays a walk-out, celebration or way off the platform on the admin's own character, on the gym's open floor

	It changes the admin's own save only. No coins, no stats, nobody else's anything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local AdminPlacesConfig = require(Config:WaitForChild("AdminPlacesConfig"))
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local EntranceConfig = require(Config:WaitForChild("EntranceConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local ShopConfig = require(Config:WaitForChild("ShopConfig"))

local ServerRoot = ServerScriptService:WaitForChild("Server")
local PlayerDataService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local ProfileOperations = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("ProfileOperations"))
local GearService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("GearService"))
local MeetFolder = ServerRoot:WaitForChild("Meet")
local CelebrationService = require(MeetFolder:WaitForChild("CelebrationService"))
local ComputerLifters = require(MeetFolder:WaitForChild("ComputerLifters"))
local LocalMeetService = require(MeetFolder:WaitForChild("LocalMeetService"))
local MeetEntrance = require(MeetFolder:WaitForChild("MeetEntrance"))

local AdminSets = {}

-- One move at a time on a character (the time it began).
local acting: { [Player]: number } = {}

type Body = { character: Model, root: BasePart, humanoid: Humanoid }

local function bodyOf(player: Player): Body?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return { character = character, root = root, humanoid = humanoid }
	end
	return nil
end

-- Free to be moved: not lifting, riding, sitting or playing a move.
local function freeBody(player: Player): (Body?, string)
	local body = bodyOf(player)
	if body == nil then
		return nil, "Your character isn't ready yet."
	end
	if player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil then
		return nil, "You're lifting in a meet. Leave it first."
	end
	if body.root.Anchored or acting[player] then
		return nil, "Finish what you're doing first."
	end
	return body, ""
end

local function rayFor(body: Body): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { body.character }
	params.RespectCanCollide = true
	return params
end

-- Something a player can stand in front of: the person or thing itself, found by the path in AdminPlacesConfig.
local function found(path: { string }): CFrame?
	local at: Instance? = Workspace
	for _, name in ipairs(path) do
		at = at and at:FindFirstChild(name)
	end
	if at and at:IsA("PVInstance") then
		return at:GetPivot()
	end
	return nil
end

function AdminSets.goTo(player: Player, id: any): (boolean, string)
	local place = if typeof(id) == "string" then AdminPlacesConfig.ById[id] else nil
	if place == nil then
		return false, "That isn't a place."
	end
	local body, why = freeBody(player)
	if body == nil then
		return false, why
	end
	local target = found(place.path)
	if target == nil then
		return false, place.name .. " isn't in the gym yet. They arrive in the first minute or two."
	end
	local allowed, refused = LocalMeetService.teleportOut(player)
	if not allowed then
		return false, refused or "Not right now."
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)
	body = bodyOf(player)
	if body == nil then
		return false, "Your character isn't ready yet."
	end
	local params = rayFor(body)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { body.character }
	overlap.RespectCanCollide = true
	local ahead = Vector3.new(target.LookVector.X, 0, target.LookVector.Z)
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit else -Vector3.zAxis
	local up = body.humanoid.HipHeight + body.root.Size.Y / 2
	-- In front of them, then to the sides, then behind: the first spot with a floor, room to stand and nothing between.
	for _, studs in ipairs({ 6, 8, 10, 4.5 }) do
		for _, turn in ipairs({ 0, 35, -35, 70, -70, 110, -110, 180 }) do
			local way = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(ahead)
			local above = target.Position + way * studs + Vector3.new(0, 1.5, 0)
			local floor = Workspace:Raycast(above, Vector3.new(0, -9, 0), params)
			-- (the floor itself, never a desk or a bike seat)
			if floor and floor.Normal.Y > 0.9 and floor.Position.Y < target.Position.Y - 1.2 then
				local stand = floor.Position + Vector3.new(0, up + 0.1, 0)
				local clear = #Workspace:GetPartBoundsInBox(CFrame.new(floor.Position + Vector3.new(0, 3.4, 0)), Vector3.new(3.2, 5.6, 3.2), overlap) == 0
				local wall = Workspace:Raycast(target.Position + Vector3.new(0, 3, 0), way * studs, params)
				if clear and wall == nil then
					body.character:PivotTo(CFrame.lookAt(stand, Vector3.new(target.Position.X, stand.Y, target.Position.Z)))
					return true, "You're with " .. place.name .. "."
				end
			end
		end
	end
	return false, "No room to stand by " .. place.name .. "."
end

-- Gives `look` (unless they own one already) and puts it on. False when their save isn't loaded.
local function wear(player: Player, look: ShopConfig.Item): boolean
	local slot = AdminPlacesConfig.SlotOfCategory[look.category]
	local pieces = PlayerDataService.getPieces(player)
	if slot == nil or pieces == nil then
		return false
	end
	local id: string? = nil
	for owned, piece in pairs(pieces) do
		if piece.look == look.id and piece.slot == slot then
			id = owned
			break
		end
	end
	id = id or PlayerDataService.grantPiece(player, { slot = slot, rarity = if look.set then "Legendary" else "Epic", look = look.id })
	return id ~= nil and PlayerDataService.setWornPiece(player, id) ~= nil
end

function AdminSets.wearSet(player: Player, id: any): (boolean, string)
	for _, set in ipairs(GearStatsConfig.Sets) do
		if set.id == id then
			local count = 0
			for _, item in ipairs(ShopConfig.Items) do
				-- (knee wraps and sleeves share the knees: the set is made with the sleeves)
				if item.set == set.id and item.category ~= "KNEE WRAPS" and wear(player, item) then
					count += 1
				end
			end
			if count == 0 then
				return false, "Nothing put on: your save hasn't loaded."
			end
			GearService.redress(player)
			return true, string.format("%s: %d pieces on.", set.name, count)
		end
	end
	return false, "That isn't a set."
end

function AdminSets.wearLook(player: Player, id: any): (boolean, string)
	local item = if typeof(id) == "string" then ShopConfig.find(id) else nil
	if item == nil or AdminPlacesConfig.SlotOfCategory[item.category] == nil then
		return false, "That isn't a piece you can put on here."
	end
	if not wear(player, item) then
		return false, "Not put on: your save hasn't loaded."
	end
	GearService.redress(player)
	return true, item.name .. " is on."
end

-- `value`: { kind = "Entrance" | "Celebration" | "Fail", ids = { id, ... } }, one of each kind at most.
function AdminSets.useMoves(player: Player, value: any): (boolean, string)
	if typeof(value) ~= "table" then
		return false, "That isn't a move."
	end
	local names: { string } = {}
	for _, kind in ipairs({ "Entrance", "Celebration", "Fail" }) do
		local id = value[kind]
		if id ~= nil then
			if not LoadoutConfig.isItem(kind, id) then
				return false, "That isn't a move."
			end
			local done = false
			local saved = PlayerDataService.update(player, function(data)
				ProfileOperations.grantLoadoutItem(data, kind, id)
				for slot = 1, LoadoutConfig.Slots do
					done = ProfileOperations.setLoadoutSlot(data, kind, slot, id)
				end
			end)
			if not saved or not done then
				return false, "Not set: your save hasn't loaded."
			end
			for _, item in ipairs(LoadoutConfig.items(kind)) do
				if item.id == id then
					table.insert(names, item.name)
				end
			end
		end
	end
	if #names == 0 then
		return false, "Pick a move first."
	end
	return true, "On for your next meet: " .. table.concat(names, ", ") .. "."
end

-- `id`: the person of a set (GymQuestConfig.Lines).
function AdminSets.finishQuest(player: Player, id: any): (boolean, string)
	local ok, message = false, "Your save hasn't loaded."
	if typeof(id) == "string" then
		PlayerDataService.update(player, function(data)
			ok, message = ProfileOperations.adminFinishSetStep(data, id)
		end)
	end
	return ok, message
end

function AdminSets.startOver(player: Player, id: any): (boolean, string)
	local ok, message = false, "Your save hasn't loaded."
	if typeof(id) == "string" then
		PlayerDataService.update(player, function(data)
			ok, message = ProfileOperations.adminResetSet(data, id)
		end)
	end
	return ok, message
end

function AdminSets.sureSpins(player: Player, _value: any): (boolean, string)
	local ok, message = false, "Your save hasn't loaded."
	PlayerDataService.update(player, function(data)
		ok, message = ProfileOperations.adminSureSpins(data)
	end)
	return ok, message
end

-- The way with the most room from where they stand, and how much (a walk-out needs a runway).
local function runway(body: Body): (Vector3, number)
	local params = rayFor(body)
	local best, most = body.root.CFrame.LookVector, 0
	for turn = 0, 330, 30 do
		local way = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(body.root.CFrame.LookVector)
		way = Vector3.new(way.X, 0, way.Z).Unit
		local hit = Workspace:Spherecast(body.root.Position, 1.6, way * 26, params)
		local room = if hit then hit.Distance else 26
		-- (a little further ahead wins over turning round)
		if room > most + (if turn == 0 then 0 else 2) then
			best, most = way, room
		end
	end
	return best, most
end

local function playEntrance(body: Body, entrance: EntranceConfig.Entrance, still: () -> boolean)
	local way, room = runway(body)
	local character = body.character
	local floorAt = body.root.Position - Vector3.new(0, body.humanoid.HipHeight + body.root.Size.Y / 2, 0)
	if entrance.rise then
		-- (down where they stand and up again a little further on, facing the open side)
		local up = body.root.Position.Y - floorAt.Y
		local final = CFrame.lookAt(floorAt + way * (2.5 + entrance.rise.short), floorAt + way * 30)
		-- (a scene that films the bar first: they wait out of its way, as at a meet)
		if entrance.rise.aside then
			character:PivotTo(CFrame.lookAlong(body.root.Position + way:Cross(Vector3.yAxis) * entrance.rise.aside, way))
		end
		MeetEntrance.rise(character, entrance, final, floorAt, function(spot: CFrame)
			character:PivotTo(spot + Vector3.new(0, up, 0))
		end, still)
		if character:GetAttribute("ActedMove") == entrance.acted then
			character:SetAttribute("ActedMove", nil)
		end
		character:SetAttribute("ActedRise", nil)
		return
	end
	character:PivotTo(CFrame.lookAt(body.root.Position, body.root.Position + way))
	local walkId, speed = MeetEntrance.walkOf(entrance, character)
	local scene = MeetEntrance.actedWalk(character, entrance)
	local studs = math.clamp(room - 5, 3, 16)
	ComputerLifters.walkBody(character, {}, CFrame.lookAt(floorAt + way * studs, floorAt + way * (studs + 10)), still,
		{ animationId = walkId, speed = speed, styleStuds = studs, onStyle = scene.start, onStopped = scene.stop })
	if still() then
		MeetEntrance.playHype(character, entrance)
	end
end

-- `value`: { kind = "Entrance" | "Celebration" | "Leave", id = string }
function AdminSets.playMove(player: Player, value: any): (boolean, string)
	local kind, id = nil :: any, nil :: any
	if typeof(value) == "table" then
		kind, id = value.kind, value.id
	end
	if typeof(id) ~= "string" then
		return false, "That isn't a move."
	end
	local entrance = if kind == "Entrance" then EntranceConfig.get(id) else nil
	local celebration = if kind == "Celebration" then CelebrationConfig.byId[id] else nil
	local leave = if kind == "Leave" then EntranceConfig.Leaves[id] else nil
	if entrance == nil and celebration == nil and leave == nil then
		return false, "That one can't be played here. Put it on and miss a lift at a meet."
	end
	local body, why = freeBody(player)
	if body == nil then
		return false, why
	end
	local allowed, refused = LocalMeetService.teleportOut(player)
	if not allowed then
		return false, refused or "Not right now."
	end
	local stand = AdminPlacesConfig.WatchAt + Vector3.new(0, body.humanoid.HipHeight + body.root.Size.Y / 2 + 0.05, 0)
	pcall(function()
		player:RequestStreamAroundAsync(stand, 4)
	end)
	if body.character.Parent == nil then
		return false, "Your character isn't ready yet."
	end
	body.character:PivotTo(CFrame.lookAt(stand, stand + AdminPlacesConfig.WatchFacing))
	if celebration then
		CelebrationService.play(body.character, celebration.id, player, true)
		return true, "Playing " .. celebration.name .. "."
	end
	local mine = os.clock()
	acting[player] = mine
	body.root.Anchored = true
	local function still(): boolean
		return acting[player] == mine and body.character.Parent ~= nil and body.humanoid.Health > 0
	end
	-- (the answer goes back at once, so the panel steps aside before the scene)
	task.spawn(function()
		local ok, problem = pcall(function()
			if entrance then
				local going = true
				MeetEntrance.keepTheme(body.character, entrance, function()
					return going and still()
				end)
				playEntrance(body, entrance, still)
				going = false
			else
				local way, room = runway(body)
				local home = body.root.CFrame + way * 2.5
				if EntranceConfig.Leaves[id].carried then
					-- (a short ride down the hall, to a door that isn't there)
					local floorAt = body.root.Position - Vector3.new(0, body.humanoid.HipHeight + body.root.Size.Y / 2, 0)
					local studs = math.clamp(room - 3, 6, 22)
					MeetEntrance.carry(body.character, id, floorAt + way * studs, function(over)
						ComputerLifters.walkBody(body.character, {}, CFrame.lookAt(floorAt + way * studs, floorAt + way * (studs + 10)), still)
						over()
					end)
					return
				end
				MeetEntrance.leave(body.character, id, home, function(spot: CFrame)
					body.character:PivotTo(spot)
				end, still)
			end
		end)
		if not ok then
			warn("[AdminSets] " .. tostring(problem))
		end
		if acting[player] == mine then
			acting[player] = nil
		end
		if body.root.Parent then
			body.root.Anchored = false
		end
	end)
	return true, "Playing it."
end

function AdminSets.left(player: Player)
	acting[player] = nil
end

return AdminSets
