--!strict
--[[
	AdminSpawner
	Server / Admin

	The admin panel's SPAWN tools (user 2026-12-14: "when the game drops I would want to be able to spawn stuff, fly
	around, anything I want really"). Only AdminService calls this, after it has checked the caller is an admin.

		catalog()   everything that can be spawned: { id, label }. Built once, from
		              - every 3D prop the rooms use (RoomProps.propNames: lockers, plants, the giant pan, buildings ...)
		              - the models in ServerStorage's RackTemplates, BarbellTemplates and PropTemplates folders
		spawn(player, id, origin, direction)
		            a copy of `id` where the admin is looking: a ray from `origin` (their camera) along `direction`
		            up to 400 studs; on what it hits, else 30 studs ahead. It stands upright on that spot, its front
		            toward the admin. Anchored, in Workspace.AdminSpawned, tags and scripts taken off the copy so no
		            game system mistakes it for a real rack or station
		undo(player) removes the newest spawned thing; clear() removes all of them
		count()      how many are out

	Spawned things are never saved: they go when the server closes. MAX_SPAWNED keeps a server from filling up.

	PERFORMANCE: nothing runs until an admin spawns something. Big props (a whole building) cost what that building costs.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local RoomProps = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("RoomProps"))

local AdminSpawner = {}

local FOLDER_NAME = "AdminSpawned"
local MAX_SPAWNED = 200
local RAY_LENGTH = 400
local MISS_DISTANCE = 30
-- How far from the middle of the map a spawn may go (a client's numbers are checked against this).
local MAX_DISTANCE_FROM_ORIGIN = 20000
-- ServerStorage folders whose models can be spawned.
local STORAGE_FOLDERS = { "RackTemplates", "BarbellTemplates", "PropTemplates" }

export type Entry = { id: string, label: string }

local entries: { Entry }? = nil
local byId: { [string]: () -> Model? } = {}
-- Newest last, for UNDO.
local spawned: { Model } = {}

-- "SBarWhey" -> "S BAR WHEY", "PowerRack_01" -> "POWER RACK 01".
local function labelFor(name: string): string
	local spaced = name:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2")
	return string.upper(spaced)
end

function AdminSpawner.catalog(): { Entry }
	if entries then
		return entries
	end
	local list: { Entry } = {}
	for _, item in ipairs(RoomProps.propNames()) do
		local id = "Prop/" .. item
		byId[id] = function(): Model?
			return RoomProps.propCopy(item, 1)
		end
		table.insert(list, { id = id, label = labelFor(item) })
	end
	for _, folderName in ipairs(STORAGE_FOLDERS) do
		local storage = ServerStorage:FindFirstChild(folderName)
		for _, child in ipairs(if storage then storage:GetChildren() else {}) do
			if child:IsA("Model") then
				local id = "Storage/" .. folderName .. "/" .. child.Name
				byId[id] = function(): Model?
					return (child :: Model):Clone()
				end
				table.insert(list, { id = id, label = labelFor(child.Name) })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.label < b.label
	end)
	entries = list
	return list
end

local function folder(): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = Workspace
	return made
end

local function isGoodVector(value: any, maxMagnitude: number): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	for _, n in ipairs({ v.X, v.Y, v.Z }) do
		if n ~= n or n == math.huge or n == -math.huge then
			return false
		end
	end
	return v.Magnitude <= maxMagnitude
end

-- Makes a copy safe to stand in the world as decoration: anchored, no scripts, no tags (so no game system that looks for
-- tagged racks, stations or prompts picks it up), no prompts.
local function tame(model: Model)
	for _, tag in ipairs(CollectionService:GetTags(model)) do
		CollectionService:RemoveTag(model, tag)
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		else
			for _, tag in ipairs(CollectionService:GetTags(d)) do
				CollectionService:RemoveTag(d, tag)
			end
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
	end
end

-- Whether it worked and what to tell the admin.
function AdminSpawner.spawn(player: Player, id: any, origin: any, direction: any): (boolean, string)
	AdminSpawner.catalog()
	local make = if typeof(id) == "string" then byId[id] else nil
	if make == nil then
		return false, "That isn't in the spawn list."
	end
	if not isGoodVector(origin, MAX_DISTANCE_FROM_ORIGIN) or not isGoodVector(direction, 2) or (direction :: Vector3).Magnitude < 0.1 then
		return false, "Couldn't tell where you're looking."
	end
	-- Prune anything removed by other means (a building's own cleanup, Studio edits).
	for index = #spawned, 1, -1 do
		if spawned[index].Parent == nil then
			table.remove(spawned, index)
		end
	end
	if #spawned >= MAX_SPAWNED then
		return false, string.format("%d things are out already: CLEAR or UNDO some first.", MAX_SPAWNED)
	end
	local model = make()
	if model == nil then
		return false, "That prop didn't load in this server."
	end
	tame(model)

	local look = (direction :: Vector3).Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder() }
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(origin :: Vector3, look * RAY_LENGTH, params)
	local spot = if hit then hit.Position else (origin :: Vector3) + look * MISS_DISTANCE
	-- Upright, its front (-Z) toward the admin.
	local flat = Vector3.new(-look.X, 0, -look.Z)
	local facing = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, -flat.Unit) else CFrame.identity
	model:PivotTo(CFrame.new(spot) * facing)
	-- Its bottom on the spot, whatever its pivot is.
	local box, size = model:GetBoundingBox()
	local bottom = box.Position.Y - size.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, spot.Y - bottom, 0))

	model:SetAttribute("SpawnedBy", player.UserId)
	model.Parent = folder()
	table.insert(spawned, model)
	return true, string.format("Spawned %s (%d out). UNDO or CLEAR removes it.", labelFor(model.Name), #spawned)
end

function AdminSpawner.undo(): (boolean, string)
	while #spawned > 0 do
		local model = table.remove(spawned) :: Model
		if model.Parent ~= nil then
			local name = labelFor(model.Name)
			model:Destroy()
			return true, string.format("Removed %s (%d left).", name, #spawned)
		end
	end
	return false, "Nothing spawned to remove."
end

function AdminSpawner.clear(): (boolean, string)
	local removed = 0
	for _, model in ipairs(spawned) do
		if model.Parent ~= nil then
			removed += 1
		end
		model:Destroy()
	end
	table.clear(spawned)
	local holder = Workspace:FindFirstChild(FOLDER_NAME)
	if holder then
		for _, child in ipairs(holder:GetChildren()) do
			removed += 1
			child:Destroy()
		end
	end
	return true, if removed > 0 then string.format("Removed everything spawned (%d).", removed) else "Nothing was spawned."
end

function AdminSpawner.count(): number
	local n = 0
	for _, model in ipairs(spawned) do
		if model.Parent ~= nil then
			n += 1
		end
	end
	return n
end

return AdminSpawner
