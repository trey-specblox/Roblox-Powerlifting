--!strict
--[[
	SafeArrival
	Server / World

	The one way to put a player somewhere far off: the TELEPORT menu, the Kitchen's doors, the lobby after getting lost.
	(user 2026-12-28: "my friend teleported to the kitchen and got stuck outside the map and coudnt do nothing make sure there is
	no bug where people teleport and get stuck")

	WHAT WENT WRONG: the Kitchen's doors moved a lifter 4,000 studs at once, before their game had any of the hall, and everyone to
	the very same point, so two who came together were pushed out of each other, over or through the glass front.

		SafeArrival.move(player, spot)   their game fetches the place first; they get off any seat, come out on the floor, and
		                                 on a free spot beside whoever stands there already. Yields. False: it did not happen.
		SafeArrival.free(player, spot)   just that free spot, for the meets' own moves (two friends who came into the meet room
		                                 together stood inside each other, two-player test 2026-12-29)

		SafeArrival.put(player, character, spot)   moves the body there NOW and holds it still until the player's own game sees the
		                                 floor under it (client World/Landing says so; LAND_SECONDS at most). Every way out of a meet
		                                 uses it (user 2027-01-01: "he fell through the map after a meet"): let go and moved at the
		                                 same moment, a slow game still sent where its body was a moment before, and a Mock Meet's
		                                 room had just been taken away there; or it fell before the gym's floor had come.
		SafeArrival.depart(player, name) before any of these when it is far: their screen closes a curtain with that name on it (client
		                                 World/TripCurtain). Yields a moment. `put` ends it, and depart(player, nil) when nothing came of it.
		SafeArrival.fetch(player, position, seconds, name)   both for a trip: the curtain, and their game fetches the place. Yields.
		SafeArrival.cancel(player)       somebody else holds or moves the body from here on.

	WHOEVER FALLS OUT OF THE WORLD all the same, in a meet too, is back where they last stood within half a second (the net below).

	AND A LOOK AT EVERYONE every CHECK_SECONDS: whoever has had no ground under them for a while, is in the Kitchen's hall but
	outside its walls, or whose game has stood still for PAUSED_SECONDS because the place never came, is taken to safety: back to the
	hall's doors, or to the lobby. Not while they are in a meet or in the tutorial's dream.
	PERFORMANCE: a look down per player every half second.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local SafeArrivalConfig = require(Config:WaitForChild("SafeArrivalConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local SafeArrival = {}

local STREAM_SECONDS = 6
local CURTAIN_SECONDS, TRIP_SECONDS = 0.25, 12
local FLOOR_UP, FLOOR_DOWN = 3, 20
local ROOM_STUDS = 4.5 -- between two who arrive at one place
local CHECK_SECONDS, CHECKS = 2, 2
local PAUSED_SECONDS = 20
local AWAY_ATTRIBUTES = { LocalMeetConfig.HallAttribute, LocalMeetConfig.PlatformAttribute, "MockMeetSlot", TutorialConfig.DreamAttribute }
-- The Kitchen's hall, in its own space: how far from it still counts as "at the Kitchen", and the walls' inside.
local HALL_NEAR = 900
local HALL_LOW, HALL_HIGH = Vector3.new(-290, -6, -113), Vector3.new(290, 44, 342)

-- Landing: how long a body is held at most, and how far under it its floor may be.
local LAND_SECONDS = 8
-- The net: how often, how fast a fall, and how soon after one the lobby is the safer place.
local NET_SECONDS, FALLING, AGAIN_SECONDS = 0.5, -25, 15

local moving: { [Player]: boolean } = {}
local landing: { [Player]: { root: BasePart, id: number } } = {}
local landingId = 0
local trips: { [Player]: number } = {}
local tripId = 0
-- Where each player last stood on a floor (the net puts them back there).
local stood: { [Player]: CFrame } = {}
local toLobby: ((player: Player) -> ())? = nil
local started = false

local function bodyOf(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

local function looking(but: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = but
	params.RespectCanCollide = true
	return params
end

local function everyBody(): { Instance }
	local list: { Instance } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

-- Whether another player's lifter is within ROOM_STUDS of `at`.
local function taken(player: Player, at: Vector3): boolean
	for _, other in ipairs(Players:GetPlayers()) do
		local _, root = bodyOf(other)
		if other ~= player and root and math.abs(root.Position.Y - at.Y) < 8
			and Vector2.new(root.Position.X - at.X, root.Position.Z - at.Z).Magnitude < ROOM_STUDS then
			return true
		end
	end
	return false
end

-- `spot` itself, or the nearest place beside or ahead of it with floor, nothing in the way to it, and nobody on it.
local function freeSpot(player: Player, spot: CFrame): CFrame
	if not taken(player, spot.Position) then
		return spot
	end
	local params = looking(everyBody())
	for ring = 1, 4 do
		for _, way in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) }) do
			local at = spot * CFrame.new(way * ROOM_STUDS * ring)
			local off = at.Position - spot.Position
			if not taken(player, at.Position) and Workspace:Raycast(spot.Position, off + off.Unit * 2, params) == nil
				and Workspace:Raycast(at.Position + Vector3.yAxis * FLOOR_UP, Vector3.yAxis * -FLOOR_DOWN, params) ~= nil then
				return at
			end
		end
	end
	return spot
end

function SafeArrival.free(player: Player, spot: CFrame): CFrame
	return freeSpot(player, spot)
end

-- Nobody lands on `player` any more: whoever calls this holds or moves the body from now on.
function SafeArrival.cancel(player: Player)
	landing[player] = nil
	player:SetAttribute(SafeArrivalConfig.Attribute, nil)
end

-- The curtain on the player's own screen closes (`name`: where to), or opens again (nil).
function SafeArrival.depart(player: Player, name: string?)
	player:SetAttribute(SafeArrivalConfig.Trip, name)
	if name == nil then
		return
	end
	tripId += 1
	local id = tripId
	trips[player] = id
	task.delay(TRIP_SECONDS, function()
		if trips[player] == id then
			player:SetAttribute(SafeArrivalConfig.Trip, nil)
		end
	end)
	task.wait(CURTAIN_SECONDS)
end

-- The curtain closes and their game fetches the place. Whoever calls this moves the body at once after it, or not at all.
function SafeArrival.fetch(player: Player, position: Vector3, seconds: number, name: string)
	SafeArrival.depart(player, name)
	local id = trips[player]
	pcall(function()
		player:RequestStreamAroundAsync(position, seconds)
	end)
	task.delay(0.5, function()
		if trips[player] == id then
			player:SetAttribute(SafeArrivalConfig.Trip, nil) -- (nothing came of it)
		end
	end)
end

-- Whether `player` only stands still because they have just landed: they may travel on (from a meet hall the way to the next
-- place leads over the place they came in from; they were refused there as "held", play test 2027-01-01).
function SafeArrival.holding(player: Player): boolean
	return landing[player] ~= nil
end

-- The player's own game has the floor (or has had long enough): they may walk.
local function letGo(player: Player, id: number)
	local entry = landing[player]
	if entry == nil or entry.id ~= id then
		return
	end
	SafeArrival.cancel(player)
	if entry.root.Parent then
		entry.root.AssemblyLinearVelocity = Vector3.zero
		entry.root.Anchored = false
	end
end

-- `spot`: where the middle of the standing body goes (its root's own place). Does not yield.
function SafeArrival.put(player: Player, character: Model, spot: CFrame)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil then
		return
	end
	local free = freeSpot(player, spot)
	-- (where they came from may have been the middle of a jump, or a floor that is gone by now)
	local hit = Workspace:Raycast(free.Position + Vector3.yAxis, Vector3.yAxis * -FLOOR_DOWN, looking(everyBody()))
	if hit == nil then
		warn(string.format("[SafeArrival] no floor at %s for %s: to the lobby instead", tostring(free.Position), player.Name))
		root.Anchored = false
		SafeArrival.depart(player, nil)
		if toLobby then
			task.spawn(toLobby, player)
			return
		end
	end
	local at = free.Position
	if hit and humanoid.RigType == Enum.HumanoidRigType.R15 then
		at = Vector3.new(at.X, hit.Position.Y + humanoid.HipHeight + root.Size.Y / 2 + 0.05, at.Z)
	end
	local look = Vector3.new(free.LookVector.X, 0, free.LookVector.Z)
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	root.Anchored = true
	character:PivotTo(CFrame.lookAt(at, at + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis)))
	-- (from now on THIS is where they last stood: the net must never take them back to the hall they just left)
	stood[player] = root.CFrame
	landingId += 1
	local id = landingId
	landing[player] = { root = root, id = id }
	player:SetAttribute(SafeArrivalConfig.Attribute, at)
	player:SetAttribute(SafeArrivalConfig.Trip, nil)
	task.delay(LAND_SECONDS, letGo, player, id)
end

-- `spot`: a point a little over the floor there, and the way to face.
-- `name`: the place, for the curtain on their screen.
function SafeArrival.move(player: Player, spot: CFrame, name: string?): boolean
	local character = bodyOf(player)
	if character == nil or moving[player] then
		return false
	end
	moving[player] = true
	SafeArrival.fetch(player, spot.Position, STREAM_SECONDS, name or "")
	moving[player] = nil
	local now, root, humanoid = bodyOf(player)
	if player.Parent == nil or now ~= character or root == nil or humanoid == nil then
		SafeArrival.depart(player, nil)
		return false
	end
	if humanoid.SeatPart or humanoid.Sit then
		local seat = humanoid.SeatPart
		local weld = seat and seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
		task.wait()
	end
	local free = freeSpot(player, spot)
	local hit = Workspace:Raycast(free.Position + Vector3.yAxis * FLOOR_UP, Vector3.yAxis * -FLOOR_DOWN, looking(everyBody()))
	local floor = if hit then hit.Position else free.Position - Vector3.yAxis * 3
	SafeArrival.put(player, character, free.Rotation + floor + Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2 + 0.1))
	return true
end

-- What is wrong with where `player` is, if anything ("Kitchen": in its hall, outside its walls).
local function problemWith(character: Model, root: BasePart): string?
	local inHall = KitchenConfig.HallOrigin:PointToObjectSpace(root.Position)
	if inHall.Magnitude < HALL_NEAR and (inHall:Min(HALL_LOW) ~= HALL_LOW or inHall:Max(HALL_HIGH) ~= HALL_HIGH) then
		return "Kitchen"
	end
	if Workspace:Raycast(root.Position + Vector3.yAxis, Vector3.yAxis * -900, looking({ character })) == nil then
		return "Sky"
	end
	return nil
end

-- `lobby(player)`: takes them there.
function SafeArrival.start(lobby: (player: Player) -> ())
	if started then
		return
	end
	started = true
	toLobby = lobby
	local landed = Instance.new("RemoteEvent")
	landed.Name = SafeArrivalConfig.Remote
	landed.Parent = ReplicatedStorage
	landed.OnServerEvent:Connect(function(player: Player)
		local entry = landing[player]
		if entry then
			letGo(player, entry.id)
		end
	end)
	-- THE NET: no ground at all under somebody who falls: back to where they last stood, and if that was no good, the lobby.
	local caughtAt: { [Player]: number } = {}
	task.spawn(function()
		while true do
			task.wait(NET_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				local character, root, humanoid = bodyOf(player)
				if character == nil or root == nil or humanoid == nil or root.Anchored or humanoid.Sit or moving[player] then
					continue
				end
				local hit = Workspace:Raycast(root.Position + Vector3.yAxis, Vector3.yAxis * -900, looking({ character }))
				if hit then
					if hit.Distance < 7 then
						stood[player] = root.CFrame
					end
				elseif root.AssemblyLinearVelocity.Y < FALLING then
					local last, before = stood[player], caughtAt[player]
					caughtAt[player] = os.clock()
					warn(string.format("[SafeArrival] %s fell out of the world at %s: caught", player.Name, tostring(root.Position)))
					if last and (before == nil or os.clock() - before > AGAIN_SECONDS) then
						SafeArrival.put(player, character, last)
					else
						stood[player] = nil
						task.spawn(lobby, player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		stood[player], caughtAt[player], landing[player], trips[player] = nil, nil, nil, nil
	end)
	local wrong: { [Player]: number } = {}
	local pausedSince: { [Player]: number } = {}
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				local character, root, humanoid = bodyOf(player)
				local away = character == nil or moving[player] == true or (humanoid :: Humanoid).Sit
				for _, attribute in ipairs(AWAY_ATTRIBUTES) do
					away = away or player:GetAttribute(attribute) ~= nil
				end
				if away or character == nil or root == nil then
					wrong[player], pausedSince[player] = nil, nil
					continue
				end
				local problem = problemWith(character, root)
				wrong[player] = if problem then (wrong[player] or 0) + 1 else nil
				pausedSince[player] = if player.GameplayPaused then pausedSince[player] or os.clock() else nil
				local stuck = pausedSince[player] ~= nil and os.clock() - pausedSince[player] > PAUSED_SECONDS
				if (wrong[player] or 0) >= CHECKS or stuck then
					warn(string.format("[SafeArrival] %s was stuck (%s) at %s: taken to safety", player.Name,
						if stuck then "the place never came" else tostring(problem), tostring(root.Position)))
					wrong[player], pausedSince[player] = nil, nil
					root.Anchored = false
					if problem == "Kitchen" and not stuck then
						task.spawn(SafeArrival.move, player, KitchenConfig.HallOrigin * KitchenConfig.ArriveSpot)
					else
						task.spawn(lobby, player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		wrong[player], pausedSince[player], moving[player] = nil, nil, nil
	end)
end

return SafeArrival
