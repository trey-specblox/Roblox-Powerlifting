--!strict
--[[
	OutdoorFinish
	Server / World

	The outside's clean realistic finish (2026-12-02, GAME_DESIGN §44.1: realistic world areas 3-4, the campus
	layout in References/Campus Layout). StarterGymBuilder calls build() at the end of the gym build:
	  - the place's Baseplate is resized to the whole campus (StarterGymConfig.OutdoorFinish.world) and becomes the
	    lawn (Looks.Lawn); its grid Texture is hidden (made fully see-through, not deleted): the grid showed through the
	    gym floors from far away;
	  - the paved areas (OutdoorFinish.paved: light concrete forecourt, market and paths, the brick Central Plaza) as
	    flat slabs on the lawn;
	  - the gym's outer walls get a thin red brick layer on their OUTSIDE faces (charcoal brick over the dark band at
	    the bottom; the gables too), so the rooms inside keep their own wall finishes.
	The other buildings are placed by their own configs (see the comment above StarterGymConfig.OutdoorFinish).
	Visual only. Returns a summary for the Output.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))

local box, decor = BuildParts.box, BuildParts.decor

local OutdoorFinish = {}

-- The outer walls (StarterGymBuilder: in Walls) and the gables (in Roofs), by name.
local OUTER_WALL = { "^Wall_Front_Left_%d+", "^Wall_Front_Right_%d+", "^Wall_Front_AboveLobby_%d+", "^Wall_Back_%d+",
	"^Wall_Left_%d+", "^Wall_Right_%d+" }
local GABLE = "^Gable_[LR]%a+_%d+"

local function isOuterWall(name: string): boolean
	for _, pattern in ipairs(OUTER_WALL) do
		if string.match(name, pattern .. "$") or string.match(name, pattern .. "_Band$") then
			return true
		end
	end
	return string.match(name, GABLE) ~= nil
end

-- The Baseplate: the whole campus's lawn, grid hidden. True when there was one.
local function lawnGround(): boolean
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if not (baseplate and baseplate:IsA("BasePart")) then
		return false
	end
	local world = StarterGymConfig.OutdoorFinish.world
	local look = StarterGymConfig.Looks.Lawn
	baseplate.Size = Vector3.new(world.x1 - world.x0, world.depth, world.z1 - world.z0)
	baseplate.CFrame = CFrame.new((world.x0 + world.x1) / 2, -world.depth / 2, (world.z0 + world.z1) / 2) -- top at y 0
	baseplate.Material = look.material
	baseplate.MaterialVariant = look.variant or ""
	baseplate.Color = look.color
	for _, child in ipairs(baseplate:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") then
			child.Transparency = 1
		end
	end
	-- Campus master plan v4 (2026-12-03): the island is round; CampusGround's lawn disc is the ground now. The square
	-- Baseplate stays (not deleted) but is hidden. It stays SOLID as a safety floor just under the lawn: a player who
	-- spawns while the server is still building (before the lawn and the gym floor exist) would otherwise fall to the
	-- sea floor and stand under the map (found in the stage 2 test). Shrunk to the largest square inside the island so
	-- no invisible corner sticks out over the sea.
	local ring = CampusConfig.Ring
	local side = math.floor(ring.lawnRadius * math.sqrt(2)) - 10
	baseplate.Size = Vector3.new(side, world.depth, side)
	baseplate.CFrame = CFrame.new(ring.centre.X, -0.2 - world.depth / 2, ring.centre.Z) -- top 0.2 under the lawn
	baseplate.Transparency = 1
	baseplate.CanCollide = true
	baseplate.CanQuery = false
	baseplate.CanTouch = false
	baseplate.CastShadow = false
	return true
end

-- A 0.06 layer on the outside face of one outer wall piece: the same shape (a WedgePart for a gable) and length.
local function brickOver(parent: Instance, wall: BasePart, centre: Vector3, thickness: number)
	local looks = StarterGymConfig.Looks
	local cf, size = wall.CFrame, wall.Size
	-- The wall's thin side is its thickness; the layer goes on the side facing away from the building's middle.
	local axes = { { v = cf.RightVector, s = size.X, i = 1 }, { v = cf.UpVector, s = size.Y, i = 2 },
		{ v = cf.LookVector, s = size.Z, i = 3 } }
	table.sort(axes, function(a, b)
		return a.s < b.s
	end)
	local thin = axes[1]
	local out = thin.v
	local away = Vector3.new(wall.Position.X - centre.X, 0, wall.Position.Z - centre.Z)
	if out:Dot(away) < 0 then
		out = -out
	end
	local layer = Instance.new(wall.ClassName) :: BasePart
	local newSize = { size.X, size.Y, size.Z }
	newSize[thin.i] = thickness
	-- Round the corners: the side walls stop at the front and back walls' inner faces, so their layers reach one wall
	-- thickness further each way (over the front/back walls' end faces); the front/back layers reach one layer
	-- thickness past the corner. (The gables already run the whole depth.)
	local long = if axes[2].i == 2 then axes[3] else axes[2] -- of the other two sides, the one that is not the height
	if string.match(wall.Name, "^Wall_Left_") or string.match(wall.Name, "^Wall_Right_") then
		newSize[long.i] += 2 * StarterGymConfig.WallThicknessStuds
	elseif string.match(wall.Name, "^Wall_Front_") or string.match(wall.Name, "^Wall_Back_") then
		newSize[long.i] += 2 * thickness
	end
	layer.Size = Vector3.new(newSize[1], newSize[2], newSize[3])
	layer.CFrame = cf + out * (thin.s / 2 + thickness / 2)
	local look = if string.match(wall.Name, "_Band$") then looks.HallWallDado else looks.ExteriorBrick
	layer.Material = look.material
	layer.MaterialVariant = look.variant or ""
	layer.Color = look.color
	layer.Anchored = true
	layer.TopSurface = Enum.SurfaceType.Smooth
	layer.BottomSurface = Enum.SurfaceType.Smooth
	layer.Name = wall.Name .. "_Brick"
	decor(layer)
	layer.CastShadow = false -- the wall behind it casts the shadow
	layer.Parent = parent
end

-- The paved areas: flat slabs on the lawn, their bottoms hidden in it. Solid to walk on; flat, so no shadow.
local function pave(parent: Instance): number
	local cfg = StarterGymConfig.OutdoorFinish
	local folder = Instance.new("Folder")
	folder.Name = "Paved"
	local edging = cfg.edging
	for _, spec in ipairs(cfg.paved) do
		local look = StarterGymConfig.Looks[spec.look]
		local part = box(folder, spec.name, Vector3.new(spec.x0, -0.1, spec.z0), Vector3.new(spec.x1, cfg.raise, spec.z1), look)
		part.CastShadow = false
		part.CanQuery = false
		-- A path's kerbs: darker strips along both long sides, on the slab and `proud` above it (no flicker).
		if (spec :: any).edge then
			local alongX = (spec.x1 - spec.x0) >= (spec.z1 - spec.z0)
			local top = cfg.raise + edging.proud
			for _, side in ipairs({ 0, 1 }) do
				local lo, hi
				if alongX then
					local z = if side == 0 then spec.z0 else spec.z1 - edging.width
					lo, hi = Vector3.new(spec.x0, cfg.raise, z), Vector3.new(spec.x1, top, z + edging.width)
				else
					local x = if side == 0 then spec.x0 else spec.x1 - edging.width
					lo, hi = Vector3.new(x, cfg.raise, spec.z0), Vector3.new(x + edging.width, top, spec.z1)
				end
				local kerb = box(folder, spec.name .. "_Edge", lo, hi, StarterGymConfig.Looks.PathEdging)
				kerb.CastShadow = false
				kerb.CanQuery = false
			end
		end
	end
	folder.Parent = parent
	return #cfg.paved
end

function OutdoorFinish.build(model: Model, plan: StarterGymConfig.Footprint): string
	local cfg = StarterGymConfig.OutdoorFinish
	local folder = Instance.new("Folder")
	folder.Name = "OutdoorFinish"
	local lawn = lawnGround()

	local centre = Vector3.new(plan.centreX, 0, (plan.frontZ + plan.hallBackZ) / 2)
	local bricks = Instance.new("Folder")
	bricks.Name = "OuterBrick"
	bricks.Parent = folder
	local layers = 0
	-- (no brick since the gym's new outside: StarterGymConfig.OutdoorFinish.brick = false; GymExterior skins the walls)
	for _, holderName in ipairs(if cfg.brick == false then {} else { "Walls", "Roofs" }) do
		local holder = model:FindFirstChild(holderName)
		if holder then
			for _, wall in ipairs(holder:GetChildren()) do
				if wall:IsA("BasePart") and wall.Transparency < 1 and isOuterWall(wall.Name) then
					brickOver(bricks, wall, centre, cfg.lining)
					layers += 1
				end
			end
		end
	end

	local paved = pave(folder)
	folder.Parent = model
	return string.format("ground %s, %d paved areas, %d outer wall brick layers",
		if lawn then "lawn" else "NOT changed (no Baseplate)", paved, layers)
end

return OutdoorFinish
