--!strict
--[[
	ChampionsWalk
	Server / World

	The Champions Walk on the plaza (campus stage 4a, 2026-12-03, GAME_DESIGN 44.6; user: "We need a leaderboard for
	every weight class, and a top 3 podium of the users characters, for each weightclass ... the path has the
	leaderboards and statues"). StarterGymBuilder calls build() after the Community Center. In
	Workspace.ChampionsWalk, from CampusConfig.ChampionsWalk and the CampusWalk_01 model:

	  - the MOST ROBUX SPENT station in the middle of the entrance (one podium, one person, its board behind it),
	    facing the people arriving (no bronze sculptures: user "remove the bronze statues")
	  - 8 stations, one per weight class (WeightClassConfig), 4 a side, light to heavy from the ring to the door: a
	    stepped top-3 podium beside the walk, facing it, and the class's board behind it (one screen, the Community
	    Center's own style: the class as its header)
	  - over every board (all 9) a loaded barbell floating, slowly turning and bobbing (client PodiumFloatSpin, the
	    PodiumFloat tag), with gold sparkles along the bar, rising embers and a warm glow (user 2026-12-03: "Make the
	    barbell float, and give it vfx")
	  - on each podium's three tops a champion's trophy (gold, silver, bronze) until the saved-leaderboards job puts
	    the class's top lifters' characters there
	  - hidden collision for all of it.
	Visual only: no game state. Returns a summary for the Output.

	PERFORMANCE: per barbell 5 parts with no collision, touch, query or shadow, two emitters (about 14 + 5 particles a
	second) and one light (no shadows): 9 lights, about 220 particles at once; each screen moves them only within
	CampusConfig.ChampionsWalk.barbell.range.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local WeightClassConfig = require(ConfigFolder:WaitForChild("WeightClassConfig"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen")) -- (faceToward)
local CentreStyle = require(script.Parent:WaitForChild("CentreStyle"))
local Trophies = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("Trophies"))

local ChampionsWalk = {}

local FLOAT_TAG = "PodiumFloat" -- (PodiumFloat.Tag: the client's PodiumFloatSpin bobs and turns what has it)
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local EMBERS = "rbxasset://textures/particles/fire_sparks_main.dds"

local blocks = 0

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, round: boolean?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if round then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.X)
		part.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = size
		part.CFrame = cf
	end
	part.Parent = parent
	blocks += 1
end

-- A copy of `item` with its pivot (its bounds' bottom middle) at `at`, its front facing `face` (flat).
local function placeItem(parent: Instance, item: string, at: Vector3, face: Vector3): (Model?, CFrame)
	local cf = CFrame.lookAt(at, at + face)
	local copy = RoomProps.propCopy(item, 1)
	if copy then
		copy:PivotTo(cf)
		copy.Parent = parent
	end
	return copy, cf
end

-- A champion's trophy standing on `top` (a point), facing `face`.
local function trophyOn(parent: Instance, kind: number, top: Vector3, face: Vector3, fit: number)
	local model = Trophies.copy(kind)
	if model == nil then
		return
	end
	model.Name = "PodiumTrophy"
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = true
		end
	end
	local _, size = model:GetBoundingBox()
	local biggest = math.max(size.X, size.Y, size.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * fit / biggest)
	end
	local box, fitted = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(box.Position)
	local at = top + Vector3.new(0, fitted.Y / 2 + 0.02, 0)
	model:PivotTo(CFrame.lookAt(at, at + face)) -- (like every prop, a trophy's front is its -Z: it faces the walk)
	model.Parent = parent
end

-- The loaded barbell floating over the board at `boardCf` (its foot), along the board, with its shine. `phase` puts the
-- boards' bobbing out of step.
local function floatBarbell(parent: Instance, boardCf: CFrame, phase: number): Model?
	local cfg = CampusConfig.ChampionsWalk.barbell
	local barbell = RoomProps.propCopy("FloatBarbell", 1)
	if barbell == nil then
		return nil
	end
	barbell.Name = "FloatingBarbell"
	barbell:PivotTo(boardCf * CFrame.new(0, cfg.lift, 0))
	local bar: BasePart? = nil
	for _, part in ipairs(barbell:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CastShadow = false
			part.Massless = true
			if part.Name == "FloatBarbell_Bar" then
				bar = part
			end
		end
	end
	-- It turns round its middle.
	local box = barbell:GetBoundingBox()
	barbell.WorldPivot = box
	if bar then
		-- Gold sparkles all along the bar (a box the bar's size: the emitter is on the bar itself).
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "Sparkles"
		sparkles.Texture = SPARKLES
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 190, 60))
		sparkles.LightEmission = 1
		sparkles.LightInfluence = 0
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		sparkles.Lifetime = NumberRange.new(0.8, 1.4)
		sparkles.Rate = 14 -- (Studio 2026-12-03: 10 at 0.7 hardly showed from the walk)
		sparkles.Speed = NumberRange.new(0.3, 1.0)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Rotation = NumberRange.new(0, 360)
		sparkles.RotSpeed = NumberRange.new(-90, 90)
		sparkles.Shape = Enum.ParticleEmitterShape.Box
		sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		sparkles.Parent = bar
		-- Warm embers drifting up from under it.
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = EMBERS
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 40))
		embers.LightEmission = 1
		embers.LightInfluence = 0
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		embers.Lifetime = NumberRange.new(1.4, 2.2)
		embers.Rate = 5
		embers.Speed = NumberRange.new(0.6, 1.2)
		embers.EmissionDirection = Enum.NormalId.Top
		embers.SpreadAngle = Vector2.new(25, 25)
		embers.Acceleration = Vector3.new(0, 0.6, 0)
		embers.Shape = Enum.ParticleEmitterShape.Box
		embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		embers.Parent = bar
		local glow = Instance.new("PointLight")
		glow.Name = "Glow"
		glow.Color = Color3.fromRGB(255, 210, 130)
		glow.Brightness = 1.2
		glow.Range = 10
		glow.Shadows = false
		glow.Parent = bar
	end
	barbell:SetAttribute("BaseCFrame", box)
	barbell:SetAttribute("FloatTurn", cfg.turn)
	barbell:SetAttribute("FloatBob", cfg.bob)
	barbell:SetAttribute("FloatRange", cfg.range)
	barbell:SetAttribute("FloatPhase", phase)
	CollectionService:AddTag(barbell, FLOAT_TAG)
	barbell.Parent = parent
	return barbell
end

function ChampionsWalk.build(): string
	local cfg = CampusConfig.ChampionsWalk
	local existing = Workspace:FindFirstChild("ChampionsWalk")
	if existing then
		existing:Destroy()
	end
	blocks = 0
	local folder = Instance.new("Folder")
	folder.Name = "ChampionsWalk"
	local solid = Instance.new("Folder")
	solid.Name = "HiddenBlocks"
	solid.Parent = folder
	local placed, missing = 0, {}
	local function note(model: Model?, item: string)
		if model then
			placed += 1
		else
			table.insert(missing, item)
		end
	end

	-- The middle of the entrance: the MOST ROBUX SPENT station facing the people arriving from the ring (north, +Z):
	-- one podium (one person) and its board behind it.
	local north = Vector3.new(0, 0, 1)
	local c = cfg.centre
	local single, scf0 = placeItem(folder, "SinglePodium", c.podium, north)
	note(single, "SinglePodium")
	block(solid, "SinglePodiumBase", scf0 * CFrame.new(0, 0.15, 0), Vector3.new(4.8, 0.3, 4.8))
	block(solid, "SinglePodiumStep", scf0 * CFrame.new(0, c.top / 2, 0), Vector3.new(3.4, c.top, 3.4))
	trophyOn(folder, 1, (scf0 * CFrame.new(0, c.top, 0)).Position, north, cfg.trophyFit)
	local cboard, ccf = placeItem(folder, "ClassBoard", c.board, north)
	note(cboard, "ClassBoard")
	block(solid, "BoardPostA", ccf * CFrame.new(4.7, 7, 0), Vector3.new(1, 14, 1))
	block(solid, "BoardPostB", ccf * CFrame.new(-4.7, 7, 0), Vector3.new(1, 14, 1))
	block(solid, "BoardPanel", ccf * CFrame.new(0, 8.15, 0), Vector3.new(8.4, 11.3, 0.6))
	local boards = 0
	local cscreen = cboard and cboard:FindFirstChild("ClassBoard_Screen", true)
	if cscreen and cscreen:IsA("BasePart") then
		CentreStyle.screen(cscreen, StyledScreen.faceToward(cscreen, north), c.header, c.lines, 30)
		boards += 1
	end
	note(floatBarbell(folder, ccf, 0), "FloatBarbell")

	-- The stations: the classes light to heavy, the left side (x < 0) first, from the ring to the door.
	local classes = WeightClassConfig.Classes
	local screens = boards
	for index, class in ipairs(classes) do
		local side = if index <= #cfg.stationZ then -1 else 1
		local z = cfg.stationZ[(index - 1) % #cfg.stationZ + 1]
		if z == nil then
			break
		end
		local toWalk = Vector3.new(-side, 0, 0)
		local podium, pcf = placeItem(folder, "ChampPodium", Vector3.new(side * cfg.podiumX, cfg.ground, z), toWalk)
		note(podium, "ChampPodium")
		block(solid, "PodiumBase", pcf * CFrame.new(0, 0.125, 0), Vector3.new(10.6, 0.25, 3.8))
		for place, top in ipairs(cfg.tops) do
			-- (Blender's +x is the model's -X once imported: the 2nd place, at Blender x -3.4, is at local X +3.4)
			local local_ = Vector3.new(-top.x, 0, 0)
			block(solid, "PodiumStep", pcf * CFrame.new(local_ + Vector3.new(0, top.h / 2, 0)), Vector3.new(3, top.h, 3))
			trophyOn(folder, place, (pcf * CFrame.new(local_ + Vector3.new(0, top.h, 0))).Position, toWalk, cfg.trophyFit)
		end
		local board, bcf = placeItem(folder, "ClassBoard", Vector3.new(side * cfg.boardX, cfg.ground, z), toWalk)
		note(board, "ClassBoard")
		block(solid, "BoardPostA", bcf * CFrame.new(4.7, 7, 0), Vector3.new(1, 14, 1))
		block(solid, "BoardPostB", bcf * CFrame.new(-4.7, 7, 0), Vector3.new(1, 14, 1))
		block(solid, "BoardPanel", bcf * CFrame.new(0, 8.15, 0), Vector3.new(8.4, 11.3, 0.6))
		local screen = board and board:FindFirstChild("ClassBoard_Screen", true)
		if screen and screen:IsA("BasePart") then
			CentreStyle.screen(screen, StyledScreen.faceToward(screen, toWalk), string.upper(class.label),
				cfg.comingSoon, 30)
			screens += 1
		end
		note(floatBarbell(folder, bcf, index * 0.7), "FloatBarbell")
	end

	folder.Parent = Workspace
	return string.format("%d pieces placed%s, %d boards, %d hidden blocks", placed,
		if #missing > 0 then " (NOT LOADED: " .. table.concat(missing, ", ") .. ")" else "", screens, blocks)
end

return ChampionsWalk
