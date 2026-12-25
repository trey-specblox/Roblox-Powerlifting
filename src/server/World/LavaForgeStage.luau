--!strict
--[[
	LavaForgeStage
	Server / World

	What the Lava set's cutscene is made of (LavaForgeConfig, GAME_DESIGN §40.3), put into ReplicatedStorage for the
	screens to copy: the scene's models (one uploaded file) and the giant, a lifter on the game's own muscle body in the
	set he forges. Display only: it gives nothing.

	PERFORMANCE: once a server, after the gym's people, so nobody's joining waits for it. One 120 kg body (shared with any
	lifter of that size) and one set of clothes; about 43,000 triangles of different models, drawn only while a scene plays.
]]

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LavaForgeConfig = require(Shared:WaitForChild("Config"):WaitForChild("LavaForgeConfig"))
local LifterBuild = require(Shared:WaitForChild("Economy"):WaitForChild("LifterBuild"))

local ServerRoot = script.Parent.Parent
local MeetFigures = require(ServerRoot:WaitForChild("Meet"):WaitForChild("MeetFigures"))
local LifterBodyService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local MuscleBody = require(ServerRoot:WaitForChild("Economy"):WaitForChild("MuscleBody"))

local LavaForgeStage = {}

local GYM_PEOPLE_WAIT = 240

local function shareModels()
	if ReplicatedStorage:FindFirstChild(LavaForgeConfig.ModelsName) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = LavaForgeConfig.ModelsName
	for _, id in ipairs(LavaForgeConfig.AssetIds) do
		local ok, loaded = pcall(function()
			return InsertService:LoadAsset(id)
		end)
		if not ok or loaded == nil then
			-- (half a scene is worse than none: nothing plays without every model)
			warn("[LavaForgeStage] the scene's models did not load: " .. tostring(loaded))
			folder:Destroy()
			return
		end
		for _, part in ipairs((loaded :: Instance):GetDescendants()) do
			if part:IsA("MeshPart") then
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
				part.Parent = folder
			end
		end
		(loaded :: Instance):Destroy()
	end
	folder.Parent = ReplicatedStorage
end

function LavaForgeStage.makeGiant()
	if ReplicatedStorage:FindFirstChild(LavaForgeConfig.GiantName) then
		return
	end
	local giant = LavaForgeConfig.Giant
	MuscleBody.letPlayersFirst()
	local figure = MeetFigures.person(ReplicatedStorage, LavaForgeConfig.GiantName, giant.skin, giant.looks, Vector3.zero,
		Vector3.new(0, 0, -1), nil, function(made)
			return LifterBodyService.prepareMember(made, LifterBuild.BuildRules.Spotter, giant.classKg, giant.level, giant.wears :: any)
		end)
	if figure == nil then
		warn("[LavaForgeStage] the giant could not be made: a Legendary goes straight to its unlock screen")
	end
end

function LavaForgeStage.start()
	shareModels()
	-- (nothing plays the scene before its models are in the game)
	if ReplicatedStorage:FindFirstChild(LavaForgeConfig.ModelsName) == nil then
		return
	end
	local gym = Workspace:WaitForChild("StarterGym", GYM_PEOPLE_WAIT)
	if gym then
		gym:WaitForChild("GymPeople", GYM_PEOPLE_WAIT)
	end
	task.wait(20)
	LavaForgeStage.makeGiant()
end

return LavaForgeStage
