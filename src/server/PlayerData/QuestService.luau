--!strict
--[[
	QuestService
	Server / PlayerData

	The coaches' daily quests (GAME_DESIGN §40.6, user 2026-11-19):

		- puts the three coaches in random upstairs rooms and the gym owner (no quest) behind the desk in his office, at
		  the points UpstairsRooms and RoomProps tag QuestConfig.CoachSpotTag (each with a "Room" attribute, see
		  CoachRoomsConfig): a MeetFigures coach in that lift's colours, with a "Talk" prompt the client's
		  CoachDialogue answers
		- QuestRemotes.GET: today's quests, for the dialogue and the quest tracker (reads only)
		- QuestRemotes.TAKE: asking a coach for their quest puts it on the player's tracker (the one write here)
		- tell(player, progress): after a meet's save (LocalMeetService), a line per quest it moved

	The progress and the strength reward are saved by the meet itself (ProfileOperations.addQuestGoodLifts, in the
	meet's one write). This service writes only the "taken" flag (ProfileOperations.takeQuest), which changes no stat.

	PERFORMANCE: four standing figures (the three coaches and, since 2026-12-02, the gym owner at his desk; anchored, no
	collision), built once.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("QuestConfig"))
local CoachingConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachingConfig"))
local CoachRoomsConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))
local GymPeopleConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymPeopleConfig"))
local HandShapeConfig = require(Shared:WaitForChild("Config"):WaitForChild("HandShapeConfig"))
local QuestRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("QuestRemotes"))

local ServerFolder = script.Parent.Parent
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ProfileOperations = require(script.Parent:WaitForChild("ProfileOperations"))
local MeetFigures = require(ServerFolder:WaitForChild("Meet"):WaitForChild("MeetFigures"))

local QuestService = {}

-- The tag the client looks for on a coach's prompt (its "Lift" attribute says which coach).
QuestService.PromptTag = "QuestCoachPrompt"

local MIN_SECONDS_BETWEEN_ASKS = 0.5
local SPOTS_SETTLE_SECONDS = 1.5 -- no new coach spot for this long: the upstairs rooms stand
local OFFICE = "Office" -- the gym owner's, on the main hall's left side

local started = false
local remotes: QuestRemotes.RemoteSet? = nil
local lastAsked: { [Player]: number } = {}
local placed: { [Instance]: boolean } = {}
local folder: Folder? = nil

-- One coach at a tagged spot: the figure, facing the way the spot says, what he does there, and his prompt.
local function placeCoach(spot: BasePart, who: string)
	if placed[spot] then
		return
	end
	placed[spot] = true
	local room = CoachRoomsConfig.Rooms[spot:GetAttribute("Room") :: any]
	local facing = spot:GetAttribute("Facing")
	local forward = if typeof(facing) == "Vector3" and facing.Magnitude > 0 then facing.Unit else spot.CFrame.LookVector
	local at = Vector3.new(spot.Position.X, spot.Position.Y - spot.Size.Y / 2, spot.Position.Z)
	local seat = spot:GetAttribute("SeatTop")
	local seatTop = if typeof(seat) == "number" then at.Y - 0.06 + seat else nil
	local coach = QuestConfig.Coaches[who]
	local look: any = if coach
		then { top = coach.shirt, trousers = coach.trousers, tag = coach.title, build = coach.body }
		else { tag = CoachingConfig.Owner.title, build = CoachingConfig.Owner.body }
	look.handsOnThighs = seatTop ~= nil
	local _, figure = MeetFigures.build(folder :: Folder, "Coach", at, at + forward * 10, seatTop, look)
	if figure == nil then
		return
	end
	local wanted = spot:GetAttribute(CoachRoomsConfig.ShoulderAttribute)
	local shoulder = figure:FindFirstChild("RightShoulder", true)
	local joint = if shoulder and shoulder:IsA("AnimationConstraint") then shoulder.Attachment0 else nil
	if typeof(wanted) == "number" and joint then
		local step = wanted - (joint.WorldPosition.Y - at.Y)
		local box = if step > 0.25
			then require(ServerFolder:WaitForChild("World"):WaitForChild("RoomProps")).propCopy("WoodCrate", 1, Vector3.new(2.8, step, 2.4))
			else nil
		if box then
			box:PivotTo(CFrame.lookAlong(at, forward))
			local middle, size = box:GetBoundingBox()
			box:PivotTo(box:GetPivot() + Vector3.new(at.X, at.Y + size.Y / 2, at.Z) - middle.Position)
			box.Name = "CoachStep"
			box.Parent = folder
			figure:PivotTo(figure:GetPivot() + Vector3.new(0, step, 0))
		end
	end
	figure.Name = if coach then "QuestCoach_" .. who else "GymOwner"
	figure:SetAttribute("Room", spot:GetAttribute("Room")) -- (the quest board says where they are)
	-- (MeetFigures.build seats the name tag just above the head, at every distance.)
	local tag = figure:FindFirstChild("CoachTag")
	if tag and tag:IsA("BillboardGui") then
		tag.MaxDistance = 40
	end
	if room then
		if not room.clipboard then
			MeetFigures.showClipboard(figure, false)
		end
		if room.fists then
			figure:SetAttribute(HandShapeConfig.HeldAttributes.Left, "Fist")
			figure:SetAttribute(HandShapeConfig.HeldAttributes.Right, "Fist")
		end
		for _, held in ipairs(room.holds or {}) do
			-- (required here: GymPeople needs the gym's own services, which start later than this file loads)
			require(ServerFolder:WaitForChild("World"):WaitForChild("GymPeople")).hold(figure, held)
		end
		figure:SetAttribute(CoachRoomsConfig.WorkAttribute, spot:GetAttribute(CoachRoomsConfig.WorkAttribute))
		figure:SetAttribute(CoachRoomsConfig.ActivityAttribute, room.activity)
		figure:AddTag(CoachRoomsConfig.ActivityTag)
	end
	local root = figure:FindFirstChild("HumanoidRootPart")
	if root == nil then
		return
	end
	if coach == nil then
		-- The gym owner gives no quest: he explains everything in the game (the Index, user 2026-12-23; client GymPeopleTalk).
		local ask = Instance.new("ProximityPrompt")
		ask.Name = "TalkPrompt"
		ask.ActionText = "Talk"
		ask.ObjectText = "Gym Owner"
		ask.KeyboardKeyCode = Enum.KeyCode.E
		ask.HoldDuration = 0
		ask.MaxActivationDistance = 15 -- (from in front of his desk)
		ask.RequiresLineOfSight = false
		ask:AddTag(GymPeopleConfig.OwnerPromptTag)
		ask.Parent = root
		return
	end
	figure:SetAttribute("Lift", who)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkPrompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = coach.name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Lift", who)
	prompt:AddTag(QuestService.PromptTag)
	prompt.Parent = root
end

-- The board outside the COACHES room: who is where on this server.
local function writeBoard(where: { [string]: string })
	local lines = {}
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		table.insert(lines, string.format("%s   ·   %s", QuestConfig.Coaches[lift].name, where[lift] or "day off"))
	end
	table.insert(lines, "The Gym Owner   ·   his office, main hall")
	for _, board in ipairs(CollectionService:GetTagged(CoachRoomsConfig.BoardTag)) do
		local index = 0
		for _, label in ipairs(board:GetDescendants()) do
			if label:IsA("TextLabel") then
				if index > 0 and lines[index] then -- (the first label is the title)
					label.Text = lines[index]
				end
				index += 1
			end
		end
	end
end

--[[
	Every server its own arrangement (user 2026-12-23: "they are going to be like in a random room doing something"): the
	three lift coaches go to three different rooms picked at random, the gym owner to his office. Called once the rooms
	stand. For tests, the workspace attribute "CoachRooms" ("Squat=Lounge,Bench=WarmUp") fixes who goes where.
]]
local function placeCoaches()
	local free: { BasePart } = {}
	local byRoom: { [string]: BasePart } = {}
	for _, spot in ipairs(CollectionService:GetTagged(QuestConfig.CoachSpotTag)) do
		local room = spot:GetAttribute("Room")
		if spot:IsA("BasePart") and typeof(room) == "string" then
			byRoom[room] = spot
			if room == OFFICE then
				task.spawn(placeCoach, spot, CoachingConfig.OwnerId)
			else
				table.insert(free, spot)
			end
		end
	end
	Random.new():Shuffle(free)
	local where: { [string]: string } = {}
	local fixed = Workspace:GetAttribute("CoachRooms")
	for lift, room in string.gmatch(if typeof(fixed) == "string" then fixed else "", "(%w+)=(%w+)") do
		local spot = byRoom[room]
		local index = spot and table.find(free, spot)
		if QuestConfig.Coaches[lift] and index then
			table.remove(free, index)
			where[lift] = room
			task.spawn(placeCoach, spot, lift)
		end
	end
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		local spot = if where[lift] == nil then table.remove(free) else nil
		if spot then
			where[lift] = spot:GetAttribute("Room") :: string
			task.spawn(placeCoach, spot, lift)
		end
	end
	for lift, room in pairs(where) do
		where[lift] = CoachRoomsConfig.Rooms[room].label
	end
	writeBoard(where)
end

--[[
	After a meet's save: one line per quest it moved, sent to that player's screen. `progress` comes from
	ProfileOperations.addQuestGoodLifts.
]]
function QuestService.tell(player: Player, progress: { ProfileOperations.QuestProgress })
	local set = remotes
	if set == nil or player.Parent == nil or #progress == 0 then
		return
	end
	local lines: { string } = {}
	for _, step in ipairs(progress) do
		local coach = QuestConfig.Coaches[step.lift]
		local name = if coach then coach.name else step.lift
		local plural = QuestConfig.Plural[step.lift] or step.lift
		if step.finished then
			local gained = if step.cnBefore and step.cnAfter
				then string.format(" +%.2f kg %s strength.", step.cnAfter - step.cnBefore, string.lower(step.lift))
				else ""
			table.insert(lines, string.format("%s's quest done: %d/%d good %s!%s", name, step.goodLifts, step.needed,
				plural, gained))
		else
			table.insert(lines, string.format("%s's quest: %d/%d good %s today.", name, step.goodLifts, step.needed, plural))
		end
	end
	-- (COACH BONDS, GAME_DESIGN §40.5, user 2026-11-28: "have stuff like quest that gives bond points") a coach's daily
	-- quest done gives that coach CoachingConfig.Bond.QuestPoints, once he's hired (the news says so, and any new level).
	local CoachingService = require(script.Parent:WaitForChild("CoachingService") :: any)
	local CoachingConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")
		:WaitForChild("CoachingConfig") :: any)
	for _, step in ipairs(progress) do
		if step.finished then
			local gain = PlayerDataService.addCoachBond(player, step.lift, CoachingConfig.Bond.QuestPoints)
			CoachingService.reportBond(player, gain, "his quest", nil, lines)
			-- (and battle pass XP; required here: BattlePassService needs this folder first)
			local pass = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("BattlePassService") :: any)
			pass.earn(player, { CoachQuest = 1 })
		end
	end
	set.news:FireClient(player, lines)
end

function QuestService.start()
	if started then
		return
	end
	started = true
	local set = QuestRemotes.createOnServer(ReplicatedStorage)
	remotes = set
	set.get.OnServerInvoke = function(player: Player): { [string]: QuestRemotes.QuestView }?
		local now = os.clock()
		if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
			return nil
		end
		lastAsked[player] = now
		local data = PlayerDataService.getData(player)
		if data == nil then
			return nil
		end
		return ProfileOperations.getDailyQuests(data, os.time())
	end
	set.take.OnServerInvoke = function(player: Player, lift: any): { [string]: QuestRemotes.QuestView }?
		if typeof(lift) ~= "string" or QuestConfig.Coaches[lift] == nil then
			return nil
		end
		local now = os.clock()
		if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
			return nil
		end
		lastAsked[player] = now
		local took = false
		PlayerDataService.update(player, function(data)
			took = ProfileOperations.takeQuest(data, lift, os.time())
		end)
		local data = PlayerDataService.getData(player)
		if not took or data == nil then
			return nil
		end
		return ProfileOperations.getDailyQuests(data, os.time())
	end

	local made = Instance.new("Folder")
	made.Name = "QuestCoaches"
	made.Parent = Workspace
	folder = made
	-- The rooms appear one after another while the gym is built: once no new spot has come for a moment, everyone goes in.
	local serial, done = 0, false
	local function spotAdded()
		serial += 1
		local mine = serial
		task.delay(SPOTS_SETTLE_SECONDS, function()
			if mine == serial and not done then
				done = true
				placeCoaches()
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(QuestConfig.CoachSpotTag):Connect(spotAdded)
	if #CollectionService:GetTagged(QuestConfig.CoachSpotTag) > 0 then
		spotAdded()
	end

	Players.PlayerRemoving:Connect(function(player)
		lastAsked[player] = nil
	end)
end

return QuestService
