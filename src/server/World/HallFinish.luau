--!strict
--[[
	HallFinish
	Server / World

	The Starter Gym main hall's clean realistic finish (2026-12-02, GAME_DESIGN §44.1: the first area of the
	realistic remake). StarterGymBuilder calls build() once the rest of the gym (and the records board) stands:
	  - a lifting platform under every gym rack: an oak centre between two rubber mats, with a dark CENTRAL logo
	    burned into the oak's front;
	  - lighter rubber aisles across the hall, midway between two rows of platforms;
	  - painted brick lining the back wall's hall side round the records board (a charcoal band along the bottom).
	The floor's rubber tiles, the brick walls under the roof and the corrugated roof deck are plain looks in
	StarterGymBuilder (StarterGymConfig.Looks HallFloor, HallWallBrick, HallRoof).

	Sizes and looks: StarterGymConfig.HallFinish and .Looks. Visual only: platforms and aisles are solid (players
	walk on them) but change no gameplay; the racks stay where TrainingStationConfig puts them. Returns a summary.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local TrainingStationConfig = require(ConfigFolder:WaitForChild("TrainingStationConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))

local box, decor = BuildParts.box, BuildParts.decor

local HallFinish = {}

-- A floor finish: solid to walk on, no shadow (it is flat), never touched or ray-tested.
local function slab(parent: Instance, name: string, low: Vector3, high: Vector3, look: StarterGymConfig.Look): BasePart
	local part = box(parent, name, low, high, look)
	part.CastShadow = false
	part.CanTouch = false
	part.CanQuery = false
	return part
end

-- One rack's platform (the rack faces -Z: its lifting space is in front, toward the entrance).
local function platform(parent: Instance, name: string, at: Vector3)
	local cfg = StarterGymConfig.HallFinish
	local looks = StarterGymConfig.Looks
	local top, bottom = at.Y + cfg.raise, at.Y - 0.04 -- its bottom hidden in the hall floor
	local z0, z1 = at.Z - cfg.platformFront, at.Z + cfg.platformBack
	local half, oak = cfg.platformHalfWidth, cfg.oakHalfWidth
	local folder = Instance.new("Folder")
	folder.Name = name
	slab(folder, "Oak", Vector3.new(at.X - oak, bottom, z0), Vector3.new(at.X + oak, top, z1), looks.PlatformOak)
	slab(folder, "Rubber_Left", Vector3.new(at.X + oak, bottom, z0), Vector3.new(at.X + half, top, z1), looks.PlatformRubber)
	slab(folder, "Rubber_Right", Vector3.new(at.X - half, bottom, z0), Vector3.new(at.X - oak, top, z1), looks.PlatformRubber)

	-- The logo: a decal on a fully transparent holder just above the oak, reading from the front.
	local logo = cfg.logo
	local height = logo.width / 4 -- the image is 4:1
	local centreZ = z0 + logo.fromFront
	local holder = Instance.new("Part")
	holder.Name = "Logo"
	holder.Anchored = true
	holder.Transparency = 1
	holder.Size = Vector3.new(logo.width, 0.05, height)
	-- Unturned, a Top-face decal reads upright for someone standing in front (-Z) of the platform (checked in Studio).
	holder.CFrame = CFrame.new(at.X, top + logo.lift - 0.025, centreZ)
	decor(holder)
	holder.CastShadow = false
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = logo.image
	decal.Color3 = logo.color
	decal.Transparency = logo.transparency
	decal.Parent = holder
	holder.Parent = folder

	folder.Parent = parent
end

--[[
	The back wall's hall side round the records board: brick from the dado to the eaves, the board left uncovered
	(it stands 0.06 off the wall, as thick as the lining). Without a board, nothing: the wall stays as it is.
]]
local function liningRoundBoard(parent: Instance, model: Model, plan: StarterGymConfig.Footprint): number
	local cfg = StarterGymConfig.HallFinish
	local looks = StarterGymConfig.Looks
	local face = plan.hallBackZ -- the back wall's inside face
	local z0, z1 = face - cfg.lining, face
	local x0, x1 = plan.hallMinX, plan.hallMaxX
	local floorY, eaveY = plan.floorY, plan.roofY - 0.1
	local dadoTop = floorY + cfg.dadoHeight

	-- The board's outline (frame included), from the parts RoomProps built (a Folder or a Model): only its parts
	-- against the wall, so the chalk tray and anything else sticking out do not widen it.
	local board = model:FindFirstChild(StarterGymConfig.RecordsWall.name, true)
	local bx0, bx1, by0, by1 = math.huge, -math.huge, math.huge, -math.huge
	if board then
		for _, part in ipairs(board:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 1 and part.Position.Z + part.Size.Z / 2 > face - 0.3 then
				bx0, bx1 = math.min(bx0, part.Position.X - part.Size.X / 2), math.max(bx1, part.Position.X + part.Size.X / 2)
				by0, by1 = math.min(by0, part.Position.Y - part.Size.Y / 2), math.max(by1, part.Position.Y + part.Size.Y / 2)
			end
		end
	end
	-- No board on this wall any more: the wall keeps its own plaster and band, as it has looked since. (Measured without
	-- one, the pieces came out endless and lay a million studs under the map, Studio 2026-12-23.)
	if bx0 > bx1 then
		return 0
	end
	local hasBoard = bx0 > x0 and bx1 < x1 and by0 > floorY and by1 < eaveY

	local count = 0
	local function piece(name: string, a: number, b: number, low: number, high: number, look: StarterGymConfig.Look)
		if b - a > 0.05 and high - low > 0.05 then
			decor(box(parent, name, Vector3.new(a, low, z0), Vector3.new(b, high, z1), look))
			count += 1
		end
	end
	if hasBoard then
		-- Either side of the board, full height (dado + brick).
		piece("BackLining_Left_Dado", bx1, x1, floorY, dadoTop, looks.HallWallDado)
		piece("BackLining_Left", bx1, x1, dadoTop, eaveY, looks.HallWallBrick)
		piece("BackLining_Right_Dado", x0, bx0, floorY, dadoTop, looks.HallWallDado)
		piece("BackLining_Right", x0, bx0, dadoTop, eaveY, looks.HallWallBrick)
		-- Above and below the board.
		piece("BackLining_Top", bx0, bx1, by1, eaveY, looks.HallWallBrick)
		piece("BackLining_Under", bx0, bx1, floorY, math.min(by0, dadoTop), looks.HallWallDado)
	else
		piece("BackLining_Dado", x0, x1, floorY, dadoTop, looks.HallWallDado)
		piece("BackLining", x0, x1, dadoTop, eaveY, looks.HallWallBrick)
	end
	return count
end

function HallFinish.build(model: Model, plan: StarterGymConfig.Footprint): string
	local cfg = StarterGymConfig.HallFinish
	local looks = StarterGymConfig.Looks
	local folder = Instance.new("Folder")
	folder.Name = "HallFinish"

	-- Platforms under the gym racks.
	local platforms = Instance.new("Folder")
	platforms.Name = "Platforms"
	platforms.Parent = folder
	local rows: { [number]: boolean } = {}
	for _, entry in ipairs(TrainingStationConfig.GymRacks) do
		platform(platforms, "Platform_" .. entry.stationId, entry.position)
		rows[entry.position.Z] = true
	end
	local platformCount = #platforms:GetChildren()

	-- Aisles across the hall, midway between the back of one row's platforms and the front of the next.
	local rowZs = {}
	for z in pairs(rows) do
		table.insert(rowZs, z)
	end
	table.sort(rowZs)
	local floorY = plan.floorY
	for index = 1, #rowZs - 1 do
		local middle = ((rowZs[index] + cfg.platformBack) + (rowZs[index + 1] - cfg.platformFront)) / 2
		slab(folder, "Aisle_" .. index, Vector3.new(plan.hallMinX, floorY - 0.04, middle - cfg.aisleWidth / 2),
			Vector3.new(plan.hallMaxX, floorY + cfg.raise, middle + cfg.aisleWidth / 2), looks.HallAisle)
	end

	local linings = liningRoundBoard(folder, model, plan)
	folder.Parent = model
	return string.format("%d rack platforms, %d aisles, %d back-wall lining pieces", platformCount,
		math.max(0, #rowZs - 1), linings)
end

return HallFinish
