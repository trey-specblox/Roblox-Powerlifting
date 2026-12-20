--!strict
--[[
	RackTemplates
	Server / Training

	Finds the template a rack is cloned from, in ServerStorage.RackTemplates.

	The older racks (PowerRack_01, ComboRack_01) are Git-tracked files that Rojo puts there. The competition combo rack
	and bench ComboRack_02 (user 2026-12-08, GAME_DESIGN §34.12 decision 15) is an uploaded group Model asset
	(art/materials/materials.json models.ComboRack_02, from art/blender/ComboRack_02.blend), like the game's bar: the
	first time it is asked for, the asset is loaded and made into the template ServerStorage.RackTemplates.ComboRack_02
	(its 15 mesh parts straight under one Model, anchored, each with its texture set as it arrived).

	resolve() YIELDS while the asset loads (once, at most LOAD_TIMEOUT seconds). FAILS SAFE: if the asset cannot be
	loaded, the rack it replaces (its `fallback`) is returned instead, with a warning, so the gym always has racks.
	Whoever clones the result must use the NAME that comes back (RackConfigurator's profile, StationLayout's layout).
]]

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local MeshTwins = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("MeshTwins"))

local RackTemplates = {}

-- The Git-tracked racks (Rojo puts them in the folder) get their twin pieces shared once, the first time any rack is
-- asked for (MeshTwins; the uploaded racks get it in build()).
local twinsShared = false

local FOLDER_NAME = "RackTemplates"
local LOAD_TIMEOUT = 15

type Uploaded = { assetId: number, fallback: string }

local UPLOADED: { [string]: Uploaded } = {
	-- (the remake after the user's eight photos, 2026-12-08. Earlier uploads, unused: 98331228547737 arrived turned the
	--  wrong way round; 92691974246527 was the first design)
	ComboRack_02 = { assetId = 109993235833767, fallback = "ComboRack_01" },
}

-- "loading" while the asset is on its way, "late" once somebody waited LOAD_TIMEOUT for it in vain, "failed" once it
-- could not be made into a template.
local state: { [string]: string } = {}

local function build(name: string, record: Uploaded, folder: Instance)
	local began = os.clock()
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(record.assetId)
	end)
	if not ok or typeof(loaded) ~= "Instance" then
		warn(string.format("[RackTemplates] %s could not be loaded; racks use %s instead: %s", name, record.fallback, tostring(loaded)))
		state[name] = "failed"
		return
	end
	local template = Instance.new("Model")
	template.Name = name
	local count = 0
	for _, part in ipairs(loaded:GetDescendants()) do
		if part:IsA("MeshPart") then
			part.Anchored = true
			part.Parent = template
			count += 1
		end
	end
	loaded:Destroy()
	if count == 0 then
		warn(string.format("[RackTemplates] %s arrived without mesh parts; racks use %s instead", name, record.fallback))
		template:Destroy()
		state[name] = "failed"
		return
	end
	MeshTwins.apply({ template })
	template.Parent = folder
	state[name] = nil
	print(string.format("[RackTemplates] %s loaded in %.1f s (%d mesh parts), %.1f s after the server started", name, os.clock() - began, count, time()))
end

--[[
	The template called `name`, and the name it really has: `name` itself, or its fallback's when an uploaded rack
	could not be loaded. nil (and `name`) when there is no such template. May yield (see the top of this file).
]]
function RackTemplates.resolve(name: string): (Model?, string)
	local folder = ServerStorage:FindFirstChild(FOLDER_NAME)
	if folder == nil then
		return nil, name
	end
	if not twinsShared then
		twinsShared = true
		for _, rack in ipairs(folder:GetChildren()) do
			if UPLOADED[rack.Name] == nil then
				MeshTwins.apply({ rack })
			end
		end
	end
	local record = UPLOADED[name]
	if record ~= nil and folder:FindFirstChild(name) == nil and state[name] ~= "failed" and state[name] ~= "late" then
		if state[name] ~= "loading" then
			state[name] = "loading"
			task.spawn(build, name, record, folder)
		end
		local waited = 0
		while state[name] == "loading" and waited < LOAD_TIMEOUT do
			waited += task.wait(0.1)
		end
		if state[name] == "loading" then
			-- (still on its way: nobody waits for it again. Racks built before it arrives get the fallback, racks built
			--  after it has arrived get the real one, since the template is then simply there)
			state[name] = "late"
			warn(string.format("[RackTemplates] %s did not arrive within %d s; racks use %s until it does", name, LOAD_TIMEOUT, record.fallback))
		end
	end
	local found = folder:FindFirstChild(name)
	if found ~= nil and found:IsA("Model") then
		return found, name
	end
	if record ~= nil then
		local fallback = folder:FindFirstChild(record.fallback)
		if fallback ~= nil and fallback:IsA("Model") then
			return fallback, record.fallback
		end
	end
	return nil, name
end

return RackTemplates
