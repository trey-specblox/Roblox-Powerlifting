--!strict
--[[
	FilmStudio
	Server / Admin

	The admin panel's CINEMATIC page (user 2026-12-29: "add a cinematic maker inside the admin panel, i want to record my self or
	a npc with like the anime gear and stuff, and i want to fill up state with npc lifters or something just for content"). For
	videos and trailers. AdminService checks the account before anything here runs; every value comes from a client, so each is
	checked against the game's own lists.

		add        puts an ACTOR where the admin's camera looks: a copy of the admin ("Me"), one of the set characters, or a made-up
		           lifter ("Lifter"); in any gear set, on any weight class and training level
		act        an actor does a walk-out, a celebration, a way off the platform or an emote, from their mark, as often as wanted
		mark       moves an actor to where the camera looks (their new mark); turn = they face the camera
		remove     takes one away; clear = all of them
		state      THE STATE ARENA FULL: a State meet with nobody in it but computer lifters (LocalMeetService.startFilm), the chosen
		           actor's double as its star, or the admin themselves lifting in it (value.me)
		stopState  ends it

	The actors are figures of the game's, so whoever films can fly round them with the free camera (client Admin/AdminFreecam) and
	has nothing to play, unless they lift in the State meet too. NOTHING IS SAVED OR PAID, and no save is touched.
	PERFORMANCE: a few actors cost what a few lifters at a meet do. A full State (up to 40 lifters) is heavy: for filming on a good PC.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local AdminConfig = require(Config:WaitForChild("AdminConfig"))
local AdminPlacesConfig = require(Config:WaitForChild("AdminPlacesConfig"))
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local EntranceConfig = require(Config:WaitForChild("EntranceConfig"))
local FilmConfig = require(Config:WaitForChild("FilmConfig"))
local GymPeopleConfig = require(Config:WaitForChild("GymPeopleConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local MeetConfig = require(Config:WaitForChild("MeetConfig"))
local ProgressionReferenceConfig = require(Config:WaitForChild("ProgressionReferenceConfig"))
local ShopConfig = require(Config:WaitForChild("ShopConfig"))
local WornPropConfig = require(Config:WaitForChild("WornPropConfig"))
local LifterBuild = require(Shared:WaitForChild("Economy"):WaitForChild("LifterBuild"))

local ServerRoot = ServerScriptService:WaitForChild("Server")
local LifterBodyService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local PlayerDataService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local MeetFolder = ServerRoot:WaitForChild("Meet")
local CelebrationService = require(MeetFolder:WaitForChild("CelebrationService"))
local ComputerLifters = require(MeetFolder:WaitForChild("ComputerLifters"))
local LocalMeetService = require(MeetFolder:WaitForChild("LocalMeetService"))
local MeetEntrance = require(MeetFolder:WaitForChild("MeetEntrance"))
local MeetFigures = require(MeetFolder:WaitForChild("MeetFigures"))

local FilmStudio = {}

local FOLDER_NAME = "FilmActors"
local RAY_LENGTH = 400
local PLAIN = Color3.fromRGB(24, 24, 28)
local random = Random.new()

type Actor = { model: Model, name: string, mark: CFrame, busy: number? }
local actors: { Actor } = {}
local making = false

local function folder(): Folder
	local found = Workspace:FindFirstChild(FOLDER_NAME)
	if found and found:IsA("Folder") then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = Workspace
	return made
end

local function prune()
	for index = #actors, 1, -1 do
		if actors[index].model.Parent == nil then
			table.remove(actors, index)
		end
	end
end

-- What the panel shows: everyone in front of the camera, in order.
function FilmStudio.names(): { string }
	prune()
	local list = {}
	for _, actor in ipairs(actors) do
		table.insert(list, actor.name)
	end
	return list
end

local function finite(value: any, most: number): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude <= most
end

-- The floor where the admin's camera looks, and the way back to the camera.
local function markFrom(player: Player, value: any): CFrame?
	if typeof(value) ~= "table" or not finite(value.origin, 20000) or not finite(value.direction, 2) or value.direction.Magnitude < 0.1 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder() }
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local origin, look = value.origin :: Vector3, (value.direction :: Vector3).Unit
	local hit = Workspace:Raycast(origin, look * RAY_LENGTH, params)
	-- (a wall, or the sky: the floor under that spot, a little this side of it)
	local spot = if hit then hit.Position - look * 0.5 else origin + look * 12
	if hit == nil or hit.Normal.Y < 0.7 then
		local down = Workspace:Raycast(spot + Vector3.new(0, 0.5, 0), Vector3.new(0, -60, 0), params)
		if down == nil then
			return nil
		end
		spot = down.Position
	else
		spot = hit.Position
	end
	local back = Vector3.new(origin.X - spot.X, 0, origin.Z - spot.Z)
	back = if back.Magnitude > 0.2 then back.Unit else Vector3.new(-look.X, 0, -look.Z).Unit
	if back ~= back then
		back = Vector3.zAxis
	end
	return CFrame.lookAlong(spot, back)
end

-- Every piece of a gear set (slot -> look), nil for a set there isn't.
local function wornOf(set: any): { [string]: string }?
	local worn: { [string]: string } = {}
	for _, item in ipairs(ShopConfig.Items) do
		local slot = AdminPlacesConfig.SlotOfCategory[item.category]
		if set ~= nil and item.set == set and slot and item.category ~= "KNEE WRAPS" then
			worn[slot] = item.id -- (of two pieces for one slot the later one: the face wrap over the badge)
		end
	end
	return if next(worn) then worn else nil
end

local function fighterOf(set: any): AdminPlacesConfig.Fighter?
	for _, fighter in ipairs(AdminPlacesConfig.Fighters) do
		if fighter.set == set then
			return fighter
		end
	end
	return nil
end

-- The numbers of a lifter `level` trained (0..1) in the class of `kg`: what decides the size of their muscles.
local function numbersFor(kg: number, level: number): { [string]: number }
	local label = string.format("%d kg", kg)
	local numbers: { [string]: number } = {}
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		local full = ProgressionReferenceConfig.get(lift, label) or ProgressionReferenceConfig.get(lift, "120 kg") or 200
		numbers[lift] = math.max(20, math.floor(full * level / 2.5 + 0.5) * 2.5)
	end
	return numbers
end

type Spec = { who: string, set: string?, kg: number, level: number }

local function specFrom(value: any): Spec?
	if typeof(value) ~= "table" or typeof(value.who) ~= "string" then
		return nil
	end
	if value.who ~= "Me" and value.who ~= "Lifter" and FilmConfig.Characters[value.who] == nil then
		return nil
	end
	if value.set ~= nil and wornOf(value.set) == nil then
		return nil
	end
	if not table.find(AdminConfig.BodyPreviewClasses, value.kg) or typeof(value.level) ~= "number" or value.level ~= value.level then
		return nil
	end
	return { who = value.who, set = value.set, kg = value.kg, level = math.clamp(value.level, 0, 1) }
end

-- A made-up lifter's plan (ComputerLifters.Plan).
local function planFor(name: string, kg: number, level: number, set: string?): ComputerLifters.Plan
	local fighter = if set then fighterOf(set) else nil
	return { name = name, classLabel = string.format("%d kg", kg), bodyweightKg = kg - random:NextInteger(1, 8) / 10,
		competitionNumber = numbersFor(kg, level), worn = if set then wornOf(set) else nil,
		entrance = if fighter then fighter.entrance else nil }
end

-- What a lifter in a set does after a lift, made or missed, at a filmed State.
local function giveMoves(model: Model, set: string?)
	local fighter = if set then fighterOf(set) else nil
	if fighter and fighter.celebration then
		model:SetAttribute(ComputerLifters.CelebrationAttribute, fighter.celebration)
	end
	if fighter and fighter.fail then
		model:SetAttribute(ComputerLifters.FailStyleAttribute, fighter.fail)
	end
end

-- The figure of `spec`, standing at `at` in `parent`. `stage`: "Gym" or "Meet" (at a meet the outfit waits for the celebration).
local function make(player: Player, spec: Spec, at: CFrame, stage: string, parent: Instance): (Model?, string)
	if spec.who == "Me" then
		local figure = LifterBodyService.ownFigure(player, parent, { worn = wornOf(spec.set), stage = stage })
		if figure == nil then
			return nil, "Your own body isn't ready yet. Try again in a moment."
		end
		local humanoid = figure:FindFirstChildOfClass("Humanoid")
		local root = figure:FindFirstChild("HumanoidRootPart")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.Sit = false
			for _, track in ipairs(humanoid:GetPlayingAnimationTracks()) do
				track:Stop(0)
			end
		end
		for _, part in ipairs(figure:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = part == root
				part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			end
		end
		MeetFigures.makeGhost(figure)
		ComputerLifters.moveBody(figure, at)
		ComputerLifters.idle(figure)
		return figure, player.DisplayName
	end
	local character = FilmConfig.Characters[spec.who]
	if character then
		local person: any = nil
		for _, one in ipairs(GymPeopleConfig.People) do
			if one.id == spec.who then
				person = one
			end
		end
		if person == nil then
			return nil, "That character isn't in the game."
		end
		local figure = MeetFigures.person(parent, person.id, person.skin, person.looks, at.Position, at.LookVector, nil, function(made)
			local want = LifterBodyService.figureWant(made, wornOf(spec.set or character.set) or {}, PLAIN, stage == "Meet")
			-- (their own hair, unless the set brings its own: a set's form out in the open)
			local props = table.clone(want.props or {})
			local form = stage == "Gym" and character.formHair == true and (spec.set or character.set) == character.set
			-- (at a meet some sets still show the hair of their form: both at once lay in the same place and flickered,
			-- user 2026-12-29)
			local haired = false
			for _, prop in ipairs(props) do
				local worn = (WornPropConfig.Props :: any)[prop]
				haired = haired or (character.formHair == true and worn ~= nil and worn.place == "Hair" and not worn.tuck)
			end
			for _, prop in ipairs(if form then {} else character.hair) do
				local own = (WornPropConfig.Props :: any)[prop]
				if not table.find(props, prop) and not (haired and own and own.place == "Hair") then
					table.insert(props, prop)
				end
			end
			want.props = props
			return LifterBodyService.prepareMember(made, LifterBuild.BuildRules.Spotter, spec.kg, spec.level, want)
		end)
		if figure == nil then
			return nil, person.name .. " could not be made."
		end
		ComputerLifters.idle(figure)
		return figure, person.name
	end
	local names = LocalMeetConfig.ComputerLifters.Names
	local plan = planFor(names[random:NextInteger(1, #names)], spec.kg, spec.level, spec.set)
	local figure = ComputerLifters.spawnBody(plan, at, random)
	if figure == nil then
		return nil, "The lifter could not be made."
	end
	ComputerLifters.hideName(figure)
	figure.Parent = parent
	return figure, plan.name
end

function FilmStudio.add(player: Player, value: any): (boolean, string)
	prune()
	local spec = specFrom(value)
	local at = markFrom(player, value)
	if spec == nil then
		return false, "That isn't somebody you can film."
	elseif at == nil then
		return false, "Look at a piece of floor first."
	elseif #actors >= FilmConfig.MostActors then
		return false, string.format("%d actors are out already. Remove one first.", FilmConfig.MostActors)
	elseif making then
		return false, "Still making the last one."
	end
	making = true
	local ok, figure, name = pcall(make, player, spec, at, "Gym", folder())
	making = false
	if not ok then
		warn("[FilmStudio] " .. tostring(figure))
		return false, "The actor could not be made."
	elseif figure == nil then
		return false, name
	end
	giveMoves(figure, spec.set or (if FilmConfig.Characters[spec.who] then FilmConfig.Characters[spec.who].set else nil))
	figure.Name = name -- (what the camera's lock-on says)
	table.insert(actors, { model = figure, name = name, mark = at })
	return true, string.format("%s is actor %d.", name, #actors)
end

local function actorOf(value: any): (Actor?, string)
	prune()
	local index = if typeof(value) == "table" then value.actor else nil
	local actor = if typeof(index) == "number" then actors[index] else nil
	return actor, if #actors == 0 then "Add an actor first." else "Pick an actor first."
end

-- The way with the most room from their mark (a walk-out needs a runway), straight ahead when that is clear.
local function runway(actor: Actor): (Vector3, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder() }
	params.RespectCanCollide = true
	local ahead = actor.mark.LookVector
	local best, most = ahead, 0
	for turn = 0, 330, 30 do
		local way = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(ahead)
		local hit = Workspace:Spherecast(actor.mark.Position + Vector3.new(0, 3, 0), 1.6, way * 26, params)
		local room = if hit then hit.Distance else 26
		if turn == 0 and room >= 10 then
			return way, room
		elseif room > most then
			best, most = way, room
		end
	end
	return best, most
end

local function playEntrance(actor: Actor, entrance: EntranceConfig.Entrance, still: () -> boolean)
	local character = actor.model
	local way, room = runway(actor)
	local floorAt = actor.mark.Position
	if entrance.rise then
		local final = CFrame.lookAlong(floorAt + way * (2.5 + entrance.rise.short), way)
		if entrance.rise.aside then
			ComputerLifters.moveBody(character, CFrame.lookAlong(floorAt + way:Cross(Vector3.yAxis) * entrance.rise.aside, way))
		end
		MeetEntrance.rise(character, entrance, final, floorAt, function(spot: CFrame)
			ComputerLifters.moveBody(character, spot)
		end, still)
		if character:GetAttribute("ActedMove") == entrance.acted then
			character:SetAttribute("ActedMove", nil)
		end
		character:SetAttribute("ActedRise", nil)
		return
	end
	ComputerLifters.moveBody(character, CFrame.lookAlong(floorAt, way))
	local walkId, speed = MeetEntrance.walkOf(entrance, character)
	local scene = MeetEntrance.actedWalk(character, entrance)
	local studs = math.clamp(room - 5, 3, 16)
	ComputerLifters.walkBody(character, {}, CFrame.lookAlong(floorAt + way * studs, way), still,
		{ animationId = walkId, speed = speed, styleStuds = studs, onStyle = scene.start, onStopped = scene.stop })
	if still() then
		MeetEntrance.playHype(character, entrance)
	end
end

-- `value`: { actor, kind = "Entrance" | "Celebration" | "Leave" | "Emote", id }. From their mark every time, so a take can be
-- filmed again.
function FilmStudio.act(_player: Player, value: any): (boolean, string)
	local actor, why = actorOf(value)
	if actor == nil then
		return false, why
	end
	local kind, id = value.kind, value.id
	if typeof(id) ~= "string" then
		return false, "Pick a move first."
	end
	local entrance = if kind == "Entrance" then EntranceConfig.get(id) else nil
	local celebration = if kind == "Celebration" then CelebrationConfig.byId[id] else nil
	local leave = if kind == "Leave" then EntranceConfig.Leaves[id] else nil
	local emote = nil
	for _, one in ipairs(EmoteConfig.List) do
		if kind == "Emote" and one.id == id then
			emote = one
		end
	end
	if entrance == nil and celebration == nil and leave == nil and emote == nil then
		return false, "That move can't be played here."
	end
	local character = actor.model
	local mine = os.clock()
	actor.busy = mine
	local function still(): boolean
		return actor.busy == mine and character.Parent ~= nil
	end
	-- (whatever they were doing is over)
	MeetEntrance.callOff(character)
	MeetEntrance.endTheme(character)
	character:SetAttribute("ActedMove", nil)
	ComputerLifters.moveBody(character, actor.mark)
	task.spawn(function()
		local ok, problem = pcall(function()
			task.wait(0.15)
			if not still() then
				return
			end
			if celebration then
				CelebrationService.play(character, celebration.id, nil, true)
			elseif emote then
				ComputerLifters.emote(character, emote.id)
			elseif entrance then
				local going = true
				MeetEntrance.keepTheme(character, entrance, function()
					return going and still()
				end)
				playEntrance(actor, entrance, still)
				going = false
			elseif leave then
				local way, room = runway(actor)
				local floorAt = actor.mark.Position
				if (leave :: any).carried then
					local studs = math.clamp(room - 3, 6, 22)
					MeetEntrance.carry(character, id, floorAt + way * studs, function(over)
						ComputerLifters.walkBody(character, {}, CFrame.lookAlong(floorAt + way * studs, way), still)
						over()
					end)
				else
					MeetEntrance.leave(character, id, CFrame.lookAlong(floorAt + way * 2.5, way), function(spot: CFrame)
						ComputerLifters.moveBody(character, spot)
					end, still)
				end
			end
		end)
		if not ok then
			warn("[FilmStudio] " .. tostring(problem))
		end
		if actor.busy == mine then
			actor.busy = nil
		end
	end)
	return true, actor.name .. " is on."
end

-- `value.turn`: just turns them to the camera where they stand.
function FilmStudio.mark(player: Player, value: any): (boolean, string)
	local actor, why = actorOf(value)
	if actor == nil then
		return false, why
	end
	if value.turn == true then
		if not finite(value.origin, 20000) then
			return false, "Couldn't tell where your camera is."
		end
		local at = actor.mark.Position
		local to = Vector3.new(value.origin.X - at.X, 0, value.origin.Z - at.Z)
		if to.Magnitude > 0.2 then
			actor.mark = CFrame.lookAlong(at, to.Unit)
		end
	else
		local at = markFrom(player, value)
		if at == nil then
			return false, "Look at a piece of floor first."
		end
		actor.mark = at
	end
	actor.busy = nil
	MeetEntrance.callOff(actor.model)
	MeetEntrance.endTheme(actor.model)
	ComputerLifters.moveBody(actor.model, actor.mark)
	return true, actor.name .. (if value.turn == true then " faces the camera." else " has a new mark.")
end

function FilmStudio.remove(_player: Player, value: any): (boolean, string)
	local actor, why = actorOf(value)
	if actor == nil then
		return false, why
	end
	actor.busy = nil
	table.remove(actors, table.find(actors, actor) :: number)
	ComputerLifters.removeBody(actor.model)
	return true, actor.name .. " is gone."
end

function FilmStudio.clear(): (boolean, string)
	for _, actor in ipairs(actors) do
		actor.busy = nil
		ComputerLifters.removeBody(actor.model)
	end
	table.clear(actors)
	return true, "Everybody is gone."
end

--[[
	THE STATE ARENA FULL. `value`: { count, star = a spec (who, set, kg, level) or nil, crowd = "Normal" | "Sets" | "Mix",
	lift, result, only, me } (FilmConfig). `me`: the admin is the star, and plays their lifts.
]]
function FilmStudio.state(player: Player, value: any): (boolean, string)
	if typeof(value) ~= "table" or not table.find(FilmConfig.StateCounts, value.count) then
		return false, "Pick how many lifters first."
	end
	if (value.lift ~= nil and not table.find(MeetConfig.LiftOrder, value.lift)) or (value.result ~= nil and value.result ~= "Pass" and value.result ~= "Fail")
		or not table.find(FilmConfig.CrowdGear, value.crowd) then
		return false, "That isn't a choice."
	end
	local star = specFrom(value.star)
	if star == nil then
		return false, "Pick who the star is first."
	end
	local able, why = LocalMeetService.canFilm(player)
	if not able then
		return false, why
	end
	if making then
		return false, "Still making the last one."
	end
	making = true
	local plans: { ComputerLifters.Plan } = {}
	local me = value.me == true
	local ok, problem = pcall(function()
		local set = star.set or (if FilmConfig.Characters[star.who] then FilmConfig.Characters[star.who].set else nil)
		local plan = planFor("STAR", star.kg, star.level, set)
		if star.who == "Me" then
			-- (your own class and numbers, and with your own gear on your own walk-out)
			for _, lift in ipairs(MeetConfig.LiftOrder) do
				plan.competitionNumber[lift] = PlayerDataService.getCompetitionNumber(player, lift) or plan.competitionNumber[lift]
			end
			plan.entrance = plan.entrance or PlayerDataService.getEntrance(player, 1)
		end
		if star.who ~= "Lifter" and not me then
			-- (made out of sight, under the map, before anything starts)
			local body, name = make(player, star, CFrame.new(0, -400, 0), "Meet", folder())
			if body == nil then
				error(name, 0)
			end
			giveMoves(body, set)
			if star.who == "Me" and set == nil then
				body:SetAttribute(ComputerLifters.CelebrationAttribute, PlayerDataService.getCelebration(player, 1))
				body:SetAttribute(ComputerLifters.FailStyleAttribute, PlayerDataService.getFailStyle(player, 1))
			end
			plan.body, plan.name = body, name
		else
			plan.name = LocalMeetConfig.ComputerLifters.Names[1]
		end
		if not me then
			table.insert(plans, plan)
		end
		local names = table.clone(LocalMeetConfig.ComputerLifters.Names)
		random:Shuffle(names)
		for index = 2, value.count do
			local name = names[(index - 2) % #names + 1]
			local bodyIs = FilmConfig.CrowdBodies[(index - 2) % #FilmConfig.CrowdBodies + 1]
			local wears = if value.crowd == "Sets" or (value.crowd == "Mix" and index % 2 == 0)
				then FilmConfig.CrowdSets[(index // (if value.crowd == "Mix" then 2 else 1)) % #FilmConfig.CrowdSets + 1] else nil
			table.insert(plans, planFor(if index - 2 >= #names then name .. " " .. index else name, bodyIs.kg, bodyIs.level, wears))
		end
		LifterBodyService.warmFigureBodies(plans)
		-- (every body made before the meet starts, so nobody pops up on a bench)
		for index, one in ipairs(plans) do
			if one.body == nil then
				local body = ComputerLifters.spawnBody(one, CFrame.new(index * 6, -400, 0), random)
				if body then
					giveMoves(body, if index == 1 and not me then star.set else nil)
					for _, wearsSet in ipairs(FilmConfig.CrowdSets) do
						local worn = wornOf(wearsSet)
						if one.worn and worn and one.worn.Singlet == worn.Singlet then
							giveMoves(body, wearsSet)
						end
					end
				end
				one.body = body
			end
		end
	end)
	making = false
	local started, message = false, if ok then "" else tostring(problem)
	if ok then
		started, message = LocalMeetService.startFilm(player, plans, { lift = value.lift, result = value.result, only = value.only == true, me = me })
	end
	if not started then
		for _, plan in ipairs(plans) do
			ComputerLifters.removeBody(plan.body)
		end
	end
	return started, message
end

function FilmStudio.stopState(): (boolean, string)
	return LocalMeetService.stopFilm()
end

return FilmStudio
