--!strict
--[[
	SantaFactoryStage
	Server / World

	What the Winter Crate's cutscene is made of (SantaFactoryConfig, GAME_DESIGN §35.2), put into ReplicatedStorage for the
	screens to copy: its models, a copy of the game's bar and plates, and Santa, a lifter on the game's own muscle body in the
	Santa set. Display only: it gives nothing.

	PERFORMANCE: once a server, after the gym's people, so nobody's joining waits for it. One 120 kg body and one set of
	clothes; about 70,000 triangles of different models, drawn only while a scene plays.
]]

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SantaFactoryConfig = require(Shared:WaitForChild("Config"):WaitForChild("SantaFactoryConfig"))
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local LifterBuild = require(Shared:WaitForChild("Economy"):WaitForChild("LifterBuild"))

local ServerRoot = script.Parent.Parent
local MeetFigures = require(ServerRoot:WaitForChild("Meet"):WaitForChild("MeetFigures"))
local LifterBodyService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local WornProps = require(ServerRoot:WaitForChild("Economy"):WaitForChild("WornProps"))
local MuscleBody = require(ServerRoot:WaitForChild("Economy"):WaitForChild("MuscleBody"))

local SantaFactoryStage = {}

local GYM_PEOPLE_WAIT = 240

local function shareModels()
	if ReplicatedStorage:FindFirstChild(SantaFactoryConfig.ModelsName) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = SantaFactoryConfig.ModelsName
	for _, id in ipairs(SantaFactoryConfig.AssetIds) do
		local ok, loaded = pcall(function()
			return InsertService:LoadAsset(id)
		end)
		if not ok or loaded == nil then
			-- (half a scene is worse than none: nothing plays without every model)
			warn("[SantaFactoryStage] the scene's models did not load: " .. tostring(loaded))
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
	-- (the bar arrives by itself a little after the server starts: Training/StationVisuals)
	task.spawn(function()
		local templates = ServerStorage:WaitForChild("BarbellTemplates", GYM_PEOPLE_WAIT)
		local bar = templates and templates:WaitForChild(SantaFactoryConfig.BarName, GYM_PEOPLE_WAIT)
		if bar then
			bar:Clone().Parent = folder
		end
	end)
end

function SantaFactoryStage.makeSanta()
	if ReplicatedStorage:FindFirstChild(SantaFactoryConfig.SantaName) then
		return
	end
	local santa = SantaFactoryConfig.Santa
	MuscleBody.letPlayersFirst()
	local figure = MeetFigures.person(ReplicatedStorage, SantaFactoryConfig.SantaName, santa.skin, santa.looks, Vector3.zero,
		Vector3.new(0, 0, -1), nil, function(made)
			return LifterBodyService.prepareMember(made, LifterBuild.BuildRules.Spotter, santa.classKg, santa.level, santa.wears :: any)
		end)
	if figure then
		WornProps.wearHead(figure, figure:FindFirstChild(ClothesConfig.FolderName) or figure, { santa.hat })
	else
		warn("[SantaFactoryStage] Santa could not be made: a Christmas thing goes straight to its unlock screen")
	end
end

function SantaFactoryStage.start()
	shareModels()
	-- (nothing plays the scene before its models are in the game)
	if ReplicatedStorage:FindFirstChild(SantaFactoryConfig.ModelsName) == nil then
		return
	end
	local gym = Workspace:WaitForChild("StarterGym", GYM_PEOPLE_WAIT)
	if gym then
		gym:WaitForChild("GymPeople", GYM_PEOPLE_WAIT)
	end
	task.wait(26) -- (after the Lava set's giant)
	SantaFactoryStage.makeSanta()
end

return SantaFactoryStage
