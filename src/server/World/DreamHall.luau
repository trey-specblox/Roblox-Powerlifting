--!strict
--[[
	DreamHall
	Server / World

	The Nationals hall a new player dreams of (TutorialDream, GAME_DESIGN §52): a copy of the real one (Meet/
	NationalsArenaVenue), away from it, so nobody walks through somebody's dream and no real Nationals is disturbed. One copy
	has four platforms: four people can dream in it at once, each on their own; a fifth gets another copy. What a dream never
	sees (the warm-up racks, the desk, the lifters' zone behind the curtain, the doors) is left out of it, and a copy nobody
	dreams in any more is taken away.

	take() gives a platform in the shape the meet system's own helpers work with (LocalMeetVenue.Platform's fields that a lift
	needs), give() hands it back.

	PERFORMANCE: the copy is only made when a new player joins; its meshes are the hall's own, already loaded.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(ConfigFolder:WaitForChild("ClothesConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local NationalsConfig = require(ConfigFolder:WaitForChild("NationalsConfig"))

local MeetFolder = script.Parent.Parent:WaitForChild("Meet")
local LifterDisplay = require(MeetFolder:WaitForChild("LifterDisplay"))
local LocalMeetVenue = require(MeetFolder:WaitForChild("LocalMeetVenue"))
local MockMeetArena = require(MeetFolder:WaitForChild("MockMeetArena"))
local NationalsArenaVenue = require(MeetFolder:WaitForChild("NationalsArenaVenue"))

local DreamHall = {}

export type Stage = {
	hall: Model,
	platform: LocalMeetVenue.Platform,
	-- the lifter's way in: behind the curtain, through its split, round to the steps, up them, to the bar
	way: { Vector3 },
	-- where the Gym Owner stands, in front of that curtain
	ownerSpot: CFrame,
	-- the opening's sweep over the crowd to this platform: { eye, look } points (the real hall's own tour)
	tour: { LocalMeetVenue.TourPoint },
	free: boolean,
}
type Hall = { model: Model, at: number, stages: { Stage } }

-- One hall apart from the next, along Z (a hall is 210 deep).
local OWNER_BESIDE = 6.2 -- (studs to the side of the bar)
-- (past Workspace.StreamingTargetRadius, 1024: 700 apart, a new player's game also fetched the whole real Nationals hall, and
-- every other dreamer's, all while it was loading; 2027-01-01)
local APART = 1400
local LEFT_OUT = { WarmUp = true, ExitPoint = true, ExitSign = true, DeskPoint = true, Desk_Solid = true, MeetDesk = true,
	CheerZone_MeetArea = true, AnnouncerSpeakers = true }
local EMPTY_SECONDS = 20
local IDLE: LifterDisplay.Idle = { name = "CENTRAL " .. NationalsConfig.EventTitle, line = NationalsConfig.EventSub,
	facts = { "CENTRAL " .. NationalsConfig.EventTitle, "ONE CHAMPION IN EVERY CLASS", "THE ROAD TO WORLDS" } }

local halls: { Hall } = {}

local function moved(value: any, by: Vector3): any
	return if typeof(value) == "Vector3" or typeof(value) == "CFrame" then value + by else value
end

local function build(at: number): Hall?
	local venue = NationalsArenaVenue.current()
	if venue == nil then
		return nil
	end
	local from = os.clock()
	local by = Vector3.new(0, 0, -APART * at)
	local model = venue.hall:Clone()
	model.Name = "DreamHall"
	CollectionService:RemoveTag(model, NationalsConfig.HallTag)
	for _, child in ipairs(model:GetChildren()) do
		if LEFT_OUT[child.Name] or string.match(child.Name, "^LiftersZone_") or string.match(child.Name, "^WarmUpLight_") then
			child:Destroy()
		end
	end
	for name in pairs(model:GetAttributes()) do
		if string.match(name, "^BehindCurtain") or name == NationalsConfig.ChantAttribute then
			model:SetAttribute(name, nil)
		end
	end
	for _, name in ipairs({ "HallMiddle", "HallCentre" }) do
		model:SetAttribute(name, moved(model:GetAttribute(name), by))
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame += by
			-- (the curtain's own places: client Meet/NationalsCurtains)
			for _, name in ipairs({ "Hinge", "Rest", "Split", "StageCentre" }) do
				local value = d:GetAttribute(name)
				if value ~= nil then
					d:SetAttribute(name, moved(value, by))
				end
			end
		elseif d:IsA("ProximityPrompt") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	-- (the screens' own writing: each is written again for its platform below)
	local screens: { { part: BasePart, face: Enum.NormalId } } = {}
	for _, gui in ipairs(model:GetDescendants()) do
		if gui:IsA("SurfaceGui") and gui.Name == "LifterDisplay" then
			local part = gui.Parent
			local face = gui.Face
			gui:Destroy()
			if part and part:IsA("BasePart") then
				table.insert(screens, { part = part, face = face })
			end
		end
	end
	local stages: { Stage } = {}
	for i, real in ipairs(venue.meet.platforms) do
		local holder = model:FindFirstChild("Platform_" .. i)
		local gear = holder and holder:FindFirstChild("Gear_" .. i)
		local staff = holder and holder:FindFirstChild("Staff")
		if holder == nil or gear == nil or staff == nil then
			continue
		end
		staff:ClearAllChildren()
		staff:SetAttribute(ClothesConfig.FirstAttribute, true)
		local zone = holder:FindFirstChild("CheerZone_Stands")
		if zone then
			zone:Destroy()
		end
		-- (a rack of its own: the real one may be set for somebody's lift)
		local old = gear:FindFirstChild("CompetitionRack")
		local realRack = real.rack
		local floor = if realRack then realRack:GetPivot() + by else nil
		if old then
			old:Destroy()
		end
		if realRack == nil or floor == nil then
			continue
		end
		local placed = MockMeetArena.placeRack(gear, floor.Position, math.pi)
		local rack = gear:FindFirstChild("CompetitionRack") :: Model?
		if not placed or rack == nil then
			continue
		end
		rack:PivotTo(floor)
		rack:SetAttribute("DeadliftAtCentre", true)
		local lamps: { BasePart } = {}
		for lamp = 1, 3 do
			local part = gear:FindFirstChild("RefLights_Lamp" .. lamp, true)
			if part and part:IsA("BasePart") then
				table.insert(lamps, part)
			end
		end
		local function each(spots: { any }): { any }
			local list = {}
			for k, spot in ipairs(spots) do
				list[k] = moved(spot, by)
			end
			return list
		end
		local platform = table.clone(real)
		platform.liftSpot = moved(real.liftSpot, by)
		platform.waitSpot = moved(real.waitSpot, by)
		platform.walkOut = each(real.walkOut)
		platform.coachSpot = moved(real.coachSpot, by)
		platform.coachDoorSpot = moved(real.coachDoorSpot, by)
		platform.chalkStandSpot = moved(real.chalkStandSpot, by)
		platform.curtainSpot = moved(real.curtainSpot, by)
		platform.refSeats = each(real.refSeats)
		platform.rack, platform.lamps, platform.gear, platform.gearHome, platform.staff = rack, lamps, gear :: any, holder :: any, staff :: any
		platform.privateTags, platform.spotters, platform.seats = {}, {}, {}
		platform.spotterLift, platform.coachLine, platform.headRefLine, platform.headRef = nil, nil, nil, nil
		platform.callerLine, platform.caller, platform.orderBoard, platform.announceLight = nil, nil, nil, nil
		local display: LifterDisplay.Handle? = nil
		for _, screen in ipairs(screens) do
			local nearest = true
			for _, other in ipairs(venue.meet.platforms) do
				nearest = nearest and math.abs(screen.part.Position.X - other.liftSpot.X) >= math.abs(screen.part.Position.X - real.liftSpot.X)
			end
			if nearest then
				local made = LifterDisplay.build(screen.part, screen.part.CFrame:VectorToWorldSpace(Vector3.fromNormalId(screen.face)), i,
					MeetConfig.LiftOrder, true, IDLE)
				display = if display then LifterDisplay.together(display, made) else made
			end
		end
		if display then
			platform.display = display
		end
		local way = { (platform.curtainSpot :: CFrame).Position }
		for _, point in ipairs(platform.walkOut) do
			table.insert(way, point)
		end
		table.insert(way, platform.liftSpot.Position)
		local tour: { LocalMeetVenue.TourPoint } = {}
		for k, point in ipairs(if venue.meet.tour then venue.meet.tour(i) else {}) do
			tour[k] = { eye = point.eye + by, look = point.look + by }
		end
		-- the Gym Owner: on the back wall like a coach, on the side away from the curtain and the back spotter, close enough behind the bar to be in the
		-- picture while he yells
		local bar, door = platform.liftSpot :: CFrame, platform.coachDoorSpot :: CFrame
		local beside = bar:PointToObjectSpace(door.Position)
		local wall = bar * Vector3.new(-math.sign(beside.X) * OWNER_BESIDE, beside.Y, beside.Z)
		local owner = CFrame.lookAt(wall, Vector3.new(bar.X, wall.Y, bar.Z))
		table.insert(stages, { hall = model, platform = platform, way = way, ownerSpot = owner, tour = tour, free = true })
	end
	if #stages == 0 then
		model:Destroy()
		return nil
	end
	model.Parent = Workspace
	CollectionService:AddTag(model, NationalsConfig.HallTag)
	print(string.format("[DreamHall] hall %d made in %.0f ms: %d parts", at, (os.clock() - from) * 1000, #model:QueryDescendants("BasePart")))
	return { model = model, at = at, stages = stages }
end

-- A free platform, in a new hall when every one is taken; nil when Nationals could not be built.
function DreamHall.take(): Stage?
	for _, hall in ipairs(halls) do
		for _, stage in ipairs(hall.stages) do
			if stage.free then
				stage.free = false
				return stage
			end
		end
	end
	local at = 1
	for _, hall in ipairs(halls) do
		at = math.max(at, hall.at + 1)
	end
	local hall = build(at)
	if hall == nil then
		return nil
	end
	table.insert(halls, hall)
	hall.stages[1].free = false
	return hall.stages[1]
end

function DreamHall.give(stage: Stage)
	LocalMeetVenue.clearStaff(stage.platform)
	LocalMeetVenue.setLights(stage.platform, nil)
	stage.free = true
	task.delay(EMPTY_SECONDS, function()
		for index, hall in ipairs(halls) do
			if hall.model == stage.hall then
				for _, other in ipairs(hall.stages) do
					if not other.free then
						return
					end
				end
				table.remove(halls, index)
				hall.model:Destroy()
				return
			end
		end
	end)
end

return DreamHall
