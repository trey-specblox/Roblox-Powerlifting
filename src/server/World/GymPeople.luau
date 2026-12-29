--!strict
--[[
	GymPeople
	Server / World

	Puts the people in the gym (GymPeopleConfig, user 2026-12-23): the front desk, the cafe, the supplement bar, the shop,
	the spa desk and the massage in CENTRAL staff clothes; members on a bike, curling, in the sauna, in the cold plunge,
	with a mug, on the massage table. Each stands (sits, lies) at their place in their room, holds what they work with,
	and has a "Talk" prompt; every screen moves them (CoachActivities, GymPeopleMoves). Display only: they give nothing
	and change nothing.

	PERFORMANCE: made one after another, and only once the first player has their body (or after a wait), so nobody's
	joining waits for them. Three bodies between them all. No collision, no touch, no queries; the root is anchored and
	nothing runs on the server afterwards.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GymPeopleConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymPeopleConfig"))
local CoachRoomsConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local HandShapeConfig = require(Shared:WaitForChild("Config"):WaitForChild("HandShapeConfig"))

local ServerRoot = script.Parent.Parent
local MeetFigures = require(ServerRoot:WaitForChild("Meet"):WaitForChild("MeetFigures"))
local LifterBodyService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local MuscleBody = require(ServerRoot:WaitForChild("Economy"):WaitForChild("MuscleBody"))
local WornProps = require(ServerRoot:WaitForChild("Economy"):WaitForChild("WornProps"))
local LifterBuild = require(Shared:WaitForChild("Economy"):WaitForChild("LifterBuild"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local CardioMachineService = require(script.Parent:WaitForChild("CardioMachineService"))

local GymPeople = {}

local GYM_WAIT_SECONDS = 90
-- The first player's body comes first; an empty server does not wait longer than this.
local FIRST_PLAYER_WAIT = 25
local TALK_STUDS = 9

type Room = { origin: Vector3, across: Vector3, inward: Vector3 }

-- A room's own frame: from the middle of its door's wall, on its floor.
local function frameOf(room: BasePart): Room?
	local door = room:GetAttribute("DoorCentre")
	if typeof(door) ~= "Vector3" then
		return nil
	end
	local from = room.Position - door
	-- (the door is on the wall the room's middle is farthest from, measured by the room's own size)
	local alongX = math.abs(from.X) / room.Size.X > math.abs(from.Z) / room.Size.Z
	local inward = if alongX then Vector3.new(math.sign(from.X), 0, 0) else Vector3.new(0, 0, math.sign(from.Z))
	local half = if alongX then room.Size.X / 2 else room.Size.Z / 2
	local middle = Vector3.new(room.Position.X, room.Position.Y - room.Size.Y / 2 + 0.06, room.Position.Z)
	return { origin = middle - inward * half, across = inward:Cross(Vector3.yAxis), inward = inward }
end

local function place(room: Room, a: number, d: number, y: number): Vector3
	return room.origin + room.across * a + room.inward * d + Vector3.new(0, y, 0)
end

local function toward(room: Room, facing: string): Vector3
	return if facing == "+a" then room.across elseif facing == "-a" then -room.across
		elseif facing == "+d" then room.inward else -room.inward
end

-- A thing in a hand: welded to it, the hand closed round it when it has a shape for that.
local function hold(figure: Model, held: GymPeopleConfig.Hold)
	local hand = figure:FindFirstChild(held.part or (held.hand .. "Hand"))
	if held.scale and hand and hand:IsA("BasePart") then
		-- (one of the worn things: a lantern)
		local made = WornProps.make(held.item, held.scale, hand, held.at, figure)
		for _, part in pairs(made) do
			part.CollisionGroup = hand.CollisionGroup
			part:SetAttribute("Tuck", nil)
		end
		if held.shape and next(made) ~= nil then
			figure:SetAttribute((HandShapeConfig.HeldAttributes :: any)[held.hand], held.shape)
		end
		return
	end
	local copy = RoomProps.propCopy(held.item, held.colourway, held.size)
	if copy == nil or hand == nil or not hand:IsA("BasePart") then
		return
	end
	copy.Name = "Held_" .. held.item
	copy:PivotTo(hand.CFrame * held.at)
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanQuery = false
			part.CollisionGroup = hand.CollisionGroup
			local weld = Instance.new("Weld")
			weld.Part0 = hand
			weld.Part1 = part
			weld.C0 = hand.CFrame:ToObjectSpace(part.CFrame)
			weld.Parent = part
		end
	end
	copy.Parent = figure
	if held.shape then
		figure:SetAttribute((HandShapeConfig.HeldAttributes :: any)[held.hand], held.shape)
	end
end

GymPeople.hold = hold -- (QuestService: what a coach works with)

-- Lays a standing figure face down on a table `top` high, its middle over `at`, its head toward `head`.
local function lieDown(figure: Model, at: Vector3, top: number, head: Vector3)
	local pivot = figure:GetPivot()
	-- how far the body reaches in front of its root part, chest to toes left out (the feet are pointed: GymPeopleMoves)
	local front = 0
	for _, name in ipairs({ "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg" }) do
		local part = figure:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local middle = pivot:PointToObjectSpace(part.Position)
			front = math.max(front, part.Size.Z / 2 - middle.Z)
		end
	end
	local position = Vector3.new(at.X, at.Y + top + front, at.Z)
	figure:PivotTo(CFrame.lookAt(position, position - Vector3.yAxis, head))
end

local function build(folder: Folder, rooms: Instance, person: GymPeopleConfig.Person)
	local outside = GymPeopleConfig.Places[person.room]
	local region = rooms:FindFirstChild("Room_" .. person.room)
	local room: Room? = if outside then { origin = outside.at, across = outside.inward:Cross(Vector3.yAxis), inward = outside.inward }
		elseif region and region:IsA("BasePart") then frameOf(region) else nil
	if room == nil then
		warn("[GymPeople] no room for " .. person.id)
		return
	end
	local at, forward = place(room, person.a, person.d, person.step or person.float or 0), toward(room, person.facing)
	local buildName = LifterBuild.BuildRules.Spotter
	local figure = MeetFigures.person(folder, person.id, person.skin, person.looks, at, forward,
		if person.seat then at.Y + person.seat else nil, function(made)
			if person.staff then
				local colours = table.clone(person.staff.colours or {})
				colours.ArmSkin = person.skin
				local hides = table.clone(GymPeopleConfig.BareArms[person.staff.outfit] or GymPeopleConfig.StaffHides)
				if GymPeopleConfig.LongSleeves[person.staff.outfit] then
					table.insert(hides, "LeftLowerArm")
					table.insert(hides, "RightLowerArm")
				end
				local body = GymPeopleConfig.OutfitBody[person.staff.outfit] or GymPeopleConfig.StaffBody
				return LifterBodyService.prepareStaff(made, buildName, { outfit = person.staff.outfit,
					classKg = body.classKg, level = body.level,
					hide = hides, colours = colours })
			end
			local body = person.body :: { classKg: number, level: number }
			return LifterBodyService.prepareMember(made, buildName, body.classKg, body.level, person.wears)
		end)
	if figure == nil then
		warn("[GymPeople] " .. person.id .. " could not be made (their body or outfit)")
		return
	end
	local outfit = figure:FindFirstChild(ClothesConfig.FolderName)
	if outfit then
		if person.staff and person.staff.props then
			WornProps.wearHead(figure, outfit, person.staff.props)
		end
		WornProps.refitHead(figure, outfit)
		for _, piece in ipairs(outfit:GetChildren()) do
			if piece:IsA("BasePart") then
				piece.CollisionGroup = (figure:FindFirstChild("Head") :: BasePart).CollisionGroup
			end
		end
	end
	if person.lie then
		lieDown(figure, at, person.lie, forward)
	end
	if person.machine then
		local props = rooms.Parent and rooms.Parent:FindFirstChild("Props")
		local machines = props and props:FindFirstChild(person.room)
		local machine = machines and machines:FindFirstChild(person.machine)
		if machine == nil or not machine:IsA("Model") or not CardioMachineService.seatPerson(figure, machine) then
			warn("[GymPeople] no machine for " .. person.id)
			figure:Destroy()
			return
		end
	end
	if outside then
		-- (always on every player's screen's side: the QUESTS menu's portrait is made from the figure, however far away it is)
		figure.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end
	for _, held in ipairs(person.holds or {}) do
		hold(figure, held)
	end
	if person.step then
		local box = RoomProps.propCopy("WoodCrate", 1, Vector3.new(2.6, person.step, 2.2))
		if box then
			box:PivotTo(CFrame.lookAt(at, at + forward))
			local middle, size = box:GetBoundingBox()
			box:PivotTo(box:GetPivot() + Vector3.new(at.X, at.Y - size.Y / 2, at.Z) - middle.Position)
			box.Name = person.id .. "_Step"
			box.Parent = folder
		end
	end
	local own = figure:FindFirstChild("HumanoidRootPart")
	for _, lays in ipairs(person.lays or {}) do
		local spot = place(room, lays.a, lays.d, lays.y)
		local stood = CFrame.lookAt(spot, spot + toward(room, lays.facing))
		if lays.scale and own and own:IsA("BasePart") then
			-- (one of the sets' own props, standing in the room: carried by the still figure's own root, in a model of its own
			-- so its moves can find it: GymPeopleMoves tips a post, slides a cut top off)
			local group = Instance.new("Model")
			group.Name = person.id .. "_" .. lays.item
			if outside then
				group.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (as the figure that works with it)
			end
			for _, part in pairs(WornProps.make(lays.item, lays.scale, own, own.CFrame:ToObjectSpace(stood), group)) do
				part:SetAttribute("Tuck", nil)
				part.CastShadow = part.Size.Magnitude > 3
			end
			if lays.solid then
				local block = Instance.new("Part")
				block.Name, block.Transparency, block.Anchored = "Solid", 1, true
				block.CanTouch, block.CanQuery, block.CastShadow = false, false, false
				block.Size = lays.solid
				block.CFrame = stood * CFrame.new(0, lays.solid.Y / 2, 0)
				block.Parent = group
			end
			group.Parent = folder
		else
			local copy = RoomProps.propCopy(lays.item, lays.colourway or 1)
			if copy then
				copy:PivotTo(stood)
				copy.Name = person.id .. "_" .. lays.item
				copy.Parent = folder
			end
		end
	end
	if person.activity then
		if person.work then
			figure:SetAttribute(CoachRoomsConfig.WorkAttribute, place(room, person.work.a, person.work.d, person.work.y))
		end
		figure:SetAttribute(CoachRoomsConfig.ActivityAttribute, person.activity)
		figure:AddTag(CoachRoomsConfig.ActivityTag)
	end
	local root = figure:FindFirstChild("HumanoidRootPart")
	if person.hello and root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TalkPrompt"
		prompt.ActionText = "Talk"
		prompt.ObjectText = person.name
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = TALK_STUDS
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute(GymPeopleConfig.PersonAttribute, person.id)
		prompt:AddTag(GymPeopleConfig.PromptTag)
		prompt.Parent = root
	end
end

function GymPeople.start()
	local gym = Workspace:WaitForChild("StarterGym", GYM_WAIT_SECONDS)
	local rooms = gym and gym:WaitForChild("Rooms", GYM_WAIT_SECONDS)
	if gym == nil or rooms == nil or gym:WaitForChild("Props", GYM_WAIT_SECONDS) == nil then
		warn("[GymPeople] no gym to put anyone in")
		return
	end
	local deadline = os.clock() + FIRST_PLAYER_WAIT
	while os.clock() < deadline do
		local first = Players:GetPlayers()[1]
		if first and LifterBodyService.hasBody(first.Character) then
			break
		end
		task.wait(0.5)
	end
	local folder = Instance.new("Folder")
	folder.Name = "GymPeople"
	folder.Parent = gym
	for _, person in ipairs(GymPeopleConfig.People) do
		if person.away then
			continue
		end
		MuscleBody.letPlayersFirst()
		local ok, problem = pcall(build, folder, rooms, person)
		if not ok then
			warn("[GymPeople] " .. person.id .. ": " .. tostring(problem))
		end
		task.wait(0.2)
	end
end

return GymPeople
