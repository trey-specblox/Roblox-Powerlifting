--!strict
--[[
	LobbyFinish
	Server / World

	The Starter Gym lobby's clean realistic finish (2026-12-02, GAME_DESIGN §44.1: realistic world area 2, after the
	main hall). StarterGymBuilder calls build() once the reception is built:
	  - the side walls lined: walnut panelling behind the reception desk (+X), painted brick with the hall's charcoal
	    band on the merch wall's side (-X);
	  - a rubber mat inside the entrance;
	  - two leafy potted plants (the rooms' SBarPlant model) by the glass front;
	  - the place's default spawn pad in the lobby made invisible (players still spawn there).
	The terrazzo floor is a plain look (StarterGymConfig.Looks.LobbyFloor) in StarterGymBuilder.

	Sizes: StarterGymConfig.LobbyFinish. Visual only. Returns a summary for the Output.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))

local box, decor = BuildParts.box, BuildParts.decor

local LobbyFinish = {}

function LobbyFinish.build(model: Model, plan: StarterGymConfig.Footprint): string
	local cfg = StarterGymConfig.LobbyFinish
	local looks = StarterGymConfig.Looks
	local t = StarterGymConfig.WallThicknessStuds
	local cx, floorY = plan.centreX, plan.floorY
	-- The lobby's inside: between the side walls' inner faces, from the glass front to the glass onto the hall.
	local leftFace, rightFace = cx + plan.lobbyHalfWidth - t / 2, cx - plan.lobbyHalfWidth + t / 2
	local frontFace, backFace = plan.frontZ, plan.hallFrontZ - t
	local ceiling = model:FindFirstChild("Lobby_Ceiling", true) :: BasePart?
	local top = if ceiling then ceiling.Position.Y - ceiling.Size.Y / 2 else plan.upperSlabBottomY
	local dadoTop = floorY + StarterGymConfig.HallFinish.dadoHeight

	local folder = Instance.new("Folder")
	folder.Name = "LobbyFinish"
	local count = 0
	local function lining(name: string, x0: number, x1: number, y0: number, y1: number, look: StarterGymConfig.Look)
		decor(box(folder, name, Vector3.new(x0, y0, frontFace), Vector3.new(x1, y1, backFace), look))
		count += 1
	end
	-- +X (the reception desk's wall): walnut floor to ceiling.
	lining("LobbyLining_Desk", leftFace - cfg.lining, leftFace, floorY, top, looks.LobbyWood)
	-- -X (the merch wall's): painted brick above the charcoal band.
	lining("LobbyLining_Merch_Dado", rightFace, rightFace + cfg.lining, floorY, dadoTop, looks.HallWallDado)
	lining("LobbyLining_Merch", rightFace, rightFace + cfg.lining, dadoTop, top, looks.HallWallBrick)

	-- The entrance mat (solid to walk on, flat: no shadow). 0.05 in from the glass: starting at the glass, its front
	-- face shared the floor's front face (flicker check, 2026-12-02).
	local mat = cfg.entranceMat
	local matPart = box(folder, "EntranceMat", Vector3.new(cx - mat.halfWidth, floorY - 0.04, frontFace + 0.05),
		Vector3.new(cx + mat.halfWidth, floorY + mat.raise, frontFace + mat.depth), looks.EntranceMat)
	matPart.CastShadow = false
	matPart.CanQuery = false

	-- The plants (decor copies of the rooms' plant), standing on the floor.
	local plants = 0
	for index, spot in ipairs(cfg.plants) do
		local copy = RoomProps.propCopy("SBarPlant", 1)
		if copy then
			local cf, size = copy:GetBoundingBox()
			local bottomCentre = cf.Position - Vector3.new(0, size.Y / 2, 0)
			local target = Vector3.new(cx + spot.x, floorY, frontFace + spot.fromFront)
			copy:PivotTo(copy:GetPivot() + (target - bottomCentre))
			copy.Name = "LobbyPlant_" .. index
			copy.Parent = folder
			plants += 1
		end
	end

	-- The default spawn pad(s) in the lobby: invisible and out of the way (they still set where players spawn).
	local hidden = 0
	for _, spawn in ipairs(Workspace:GetDescendants()) do
		if spawn:IsA("SpawnLocation") then
			local p = spawn.Position
			if p.X > rightFace and p.X < leftFace and p.Z > frontFace and p.Z < backFace then
				spawn.Transparency = 1
				spawn.CanCollide = false
				spawn.CanQuery = false
				spawn.CastShadow = false
				for _, child in ipairs(spawn:GetChildren()) do
					if child:IsA("Decal") or child:IsA("Texture") then
						child.Transparency = 1
					end
				end
				hidden += 1
			end
		end
	end

	folder.Parent = model
	return string.format("%d wall linings, an entrance mat, %d plants, %d spawn pad(s) hidden", count, plants, hidden)
end

return LobbyFinish
