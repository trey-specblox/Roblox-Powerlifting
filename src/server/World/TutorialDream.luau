--!strict
--[[
	TutorialDream
	Server / World

	THE DREAM a brand-new player's game opens on (TutorialConfig.Dream, GAME_DESIGN §52, user 2026-12-26: "I want players to
	immediately be put into a high energy meet, with the gym owner telling him what to do"): they are their future self
	(Economy/DreamBody) on a Nationals platform of their own (DreamHall) with the last squat, bench and deadlift to go. The
	lifts are the real thing: the meet's own animations (Meet/MeetLiftAnimation) and the real minigames (Lifting/
	LiftAttemptService) at the player's own light weight, with a huge bar shown. Then their own body again, and in front of the
	gym.

	EVERY LIFT HAS TO BE MADE (user 2026-12-27: "make sure the user has to actually complete the lift before moving on"): a miss
	is lifted again, each time easier (TutorialConfig.Dream.Help), until it is good. Only SKIP gets past one.

	The player's own screen draws it (client World/DreamScene) from what `phase` it is told:
		Intro    the hall, the walk to the bar                    answered by Next (or IntroSeconds)
		Ready    { lift, shownKg, says, again, missed }: how it is played  answered by Next = LIFT (it waits as long as it takes)
		Lifting  the minigame runs
		Result   { lift, good, won }
		Celebrate { lift, id }: a good one is celebrated, in front of the bar
		Power    before the last: they turn into the Golden King  answered by Next (or PowerSeconds)
		Won      the last one is down: the champion's moment (WinSeconds)
		Wake     white; the bedroom                               answered by Next = on their feet (or WakeSeconds)
		Awake    their own body stands ready (the bedroom may show it)
		Gym      they stand in front of the gym

	Nothing of the dream is saved but that it is over; it pays through TutorialService like every step.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ClothesConfig = require(ConfigFolder:WaitForChild("ClothesConfig"))
local CoachingConfig = require(ConfigFolder:WaitForChild("CoachingConfig"))
local GearSkinConfig = require(ConfigFolder:WaitForChild("GearSkinConfig"))
local LiftAttemptConfig = require(ConfigFolder:WaitForChild("LiftAttemptConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetSoundConfig = require(ConfigFolder:WaitForChild("MeetSoundConfig"))
local StationAnimationConfig = require(ConfigFolder:WaitForChild("StationAnimationConfig"))
local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))
local AttemptChoice = require(Shared:WaitForChild("Meet"):WaitForChild("AttemptChoice"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local ModifierChannel = require(Shared:WaitForChild("Modifiers"):WaitForChild("ModifierChannel"))
local ModifierSet = require(Shared:WaitForChild("Modifiers"):WaitForChild("ModifierSet"))

local ServerFolder = script.Parent.Parent
local EconomyFolder = ServerFolder:WaitForChild("Economy")
local DreamBody = require(EconomyFolder:WaitForChild("DreamBody"))
local GearService = require(EconomyFolder:WaitForChild("GearService"))
local LifterBodyService = require(EconomyFolder:WaitForChild("LifterBodyService"))
local LiftAttemptService = require(ServerFolder:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))
local CelebrationService = require(ServerFolder:WaitForChild("Meet"):WaitForChild("CelebrationService"))
local LocalMeetVenue = require(ServerFolder:WaitForChild("Meet"):WaitForChild("LocalMeetVenue"))
local MeetEntrance = require(ServerFolder:WaitForChild("Meet"):WaitForChild("MeetEntrance"))
local MeetLiftAnimation = require(ServerFolder:WaitForChild("Meet"):WaitForChild("MeetLiftAnimation"))
local PlayerDataService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local DreamHall = require(script.Parent:WaitForChild("DreamHall"))
local SafeArrival = require(script.Parent:WaitForChild("SafeArrival"))

local TutorialDream = {}

local D = TutorialConfig.Dream
local DRESS_SECONDS = 45
local STREAM_SECONDS = 6
local OWNER_WAIT_SECONDS = 15
-- The hall is sent to their screen until it says it stands there; asked again every FETCH_EVERY seconds. After FETCH_MOST there is
-- no dream: they start in front of the gym. (Once in a Studio test it never came: a dream of blue sky; 2026-12-29)
local FETCH_EVERY, FETCH_MOST = 7, 35
local COMMAND_SECONDS = 1.6
local LIFT_SECONDS = LiftAttemptConfig.MaxAttemptSeconds + 5

type Dream = { character: Model, next: boolean, skipped: boolean, handle: MeetLiftAnimation.Handle? }
local dreams: { [Player]: Dream } = {}
local remote: RemoteEvent? = nil

local function tell(player: Player, phase: string, more: { [string]: any }?)
	local message = more or {}
	message.phase = phase
	if remote and player.Parent then
		remote:FireClient(player, message)
	end
end

local function rootOf(character: Model): (BasePart?, Humanoid?)
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil, character:FindFirstChildOfClass("Humanoid")
end

-- `spot`: on the floor.
local function standAt(character: Model, spot: CFrame, anchored: boolean)
	local root, humanoid = rootOf(character)
	if root and humanoid then
		root.Anchored = anchored
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(spot * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	end
end

-- The same out in the world: held still until the player's own game has the ground there (SafeArrival).
local function landAt(player: Player, character: Model, spot: CFrame)
	local root, humanoid = rootOf(character)
	if root and humanoid then
		SafeArrival.put(player, character, spot * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	end
end

-- On the ground in front of the gym, looking at it.
local function frontOfGym(character: Model): CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Instance }
	local ground = Workspace:Raycast(D.GymFront + Vector3.new(0, 10, 0), Vector3.new(0, -40, 0), params)
	local spot = if ground then ground.Position else D.GymFront - Vector3.new(0, 6, 0)
	return CFrame.lookAt(spot, Vector3.new(D.GymFrontLooks.X, spot.Y, D.GymFrontLooks.Z))
end

-- Whether the character stands in the body it should have now, with its clothes on.
local function dressed(player: Player, character: Model): boolean
	return LifterBodyService.wornLook(character) == LifterBodyService.wantedLook(player)
		and character:FindFirstChild(ClothesConfig.FolderName) ~= nil
end

local function weightFor(player: Player, lift: string): number?
	local cn = PlayerDataService.getCompetitionNumber(player, lift)
	if typeof(cn) ~= "number" or cn <= 0 then
		return nil
	end
	local step = LocalMeetConfig.WeightStepKg
	local least, most = AttemptChoice.bounds(cn, step)
	return math.clamp(math.floor(cn * D.LiftShare / step + 1e-6) * step, least, most)
end

-- What makes try number `try` at a lift easier.
local function helpFor(try: number): ModifierSet.ModifierSet
	local help = D.Help[math.min(try, #D.Help)]
	local set = ModifierSet.create()
	ModifierSet.add(set, { channel = ModifierChannel.BaseDifficulty, operation = "Multiply", value = help.difficulty, source = "Dream" })
	if help.technique > 0 then
		ModifierSet.add(set, { channel = ModifierChannel.EffectiveTechnique, operation = "Add", value = help.technique, source = "Dream" })
	end
	return set
end

-- Their screen says it is done with what it was told, or presses LIFT.
function TutorialDream.next(player: Player)
	local dream = dreams[player]
	if dream then
		dream.next = true
	end
end

-- SKIP: straight to waking up.
function TutorialDream.skip(player: Player)
	local dream = dreams[player]
	if dream and not dream.skipped then
		dream.skipped = true
		LiftAttemptService.abandon(player)
	end
end

-- (the dream broke off with an error: nothing of it is left behind)
function TutorialDream.forget(player: Player)
	dreams[player] = nil
	LiftAttemptService.setFreeAttemptsBlocked(player, false)
end

function TutorialDream.isDreaming(player: Player): boolean
	return dreams[player] ~= nil
end

--[[
	The whole dream, from the hall to the gym's front. Yields. `heard(name)`: how far they got (the funnel). Returns whether
	they woke up; false: they left, or there was no hall (then nothing was shown, and they are in their own body).
]]
-- Second result: true when it broke off because they have a new character (a reset): it can begin again.
function TutorialDream.run(player: Player, heard: (string) -> ()): (boolean, boolean?)
	if dreams[player] or remote == nil then
		return false
	end
	-- (the hall is built once, some seconds into a new server)
	local waited = os.clock()
	local stage = DreamHall.take()
	while stage == nil and player.Parent and os.clock() - waited < DRESS_SECONDS do
		task.wait(1)
		stage = DreamHall.take()
	end
	if stage == nil then
		warn("[TutorialDream] no hall to dream in for " .. player.Name)
		return false
	end
	local place = stage :: DreamHall.Stage
	local platform = place.platform
	while player.Parent and (player.Character == nil or not dressed(player, player.Character :: Model)) and os.clock() - waited < DRESS_SECONDS do
		task.wait(0.1)
	end
	local character = player.Character
	local rack = platform.rack
	if player.Parent == nil or character == nil or rack == nil then
		DreamHall.give(place)
		return false
	end
	local dream: Dream = { character = character, next = false, skipped = false, handle = nil }
	dreams[player] = dream
	-- (who they really are, made while they dream; only this player's game gets it)
	local selfHolder = Instance.new("Folder")
	selfHolder.Name = D.SelfName
	selfHolder.Parent = player:FindFirstChildOfClass("PlayerGui")

	local function still(): boolean
		return dreams[player] == dream and player.Parent ~= nil and player.Character == character
	end
	local function awakeNow(): boolean
		return dream.skipped or not still()
	end
	-- Waits for `done`, at most so long; false once the dream is over.
	local function wait_(seconds: number, done: (() -> boolean)?): boolean
		local ends = os.clock() + seconds
		while not awakeNow() and os.clock() < ends do
			if done and done() then
				break
			end
			task.wait(0.05)
		end
		return not awakeNow()
	end
	local function answered(): boolean
		return dream.next
	end
	local sound = LocalMeetRemotes.createOnServer(ReplicatedStorage).sound
	local barAt = rack:GetPivot().Position
	local function bar(cue: string, after: number?)
		task.delay(after or 0, function()
			if still() and not dream.skipped then
				sound:FireClient(player, cue, barAt)
			end
		end)
	end

	-- The head referee's command, `after` so many seconds: his words, his clap and his voice, as at every meet.
	local function command(line: string?, after: number?)
		if line then
			bar("Clap", after)
			bar(MeetSoundConfig.RefereeCues[line], after)
			task.delay(after or 0, function()
				if still() and not dream.skipped then
					LocalMeetVenue.refereeSays(platform, line)
					task.wait(COMMAND_SECONDS)
					LocalMeetVenue.refereeSays(platform, nil)
				end
			end)
		end
	end

	-- Their name on the big screens.
	local best: { [string]: number } = {}
	local function screens(status: { string }, mood: ("good" | "bad")?)
		local total = 0
		for _, entry in ipairs(D.Lifts) do
			total += entry.shownKg
		end
		LocalMeetVenue.showLifter(platform, { name = string.upper(player.DisplayName), classLabel = tostring(D.Look.classKg), bodyweightKg = D.Look.classKg,
			forecastTotalKg = total, best = best, status = status, mood = mood, facts = { "THE LAST LIFTS OF NATIONALS" } })
	end

	-- A good lift celebrated on the spot.
	local function celebrate(entry: TutorialConfig.DreamLift)
		standAt(character, platform.liftSpot, true)
		tell(player, "Celebrate", { lift = entry.lift, id = entry.celebration })
		wait_(CelebrationService.play(character, entry.celebration, player, false) + 0.3)
	end

	-- The Golden King's gear, put on at once but kept out of sight until the white of their screen (client DreamScene moves that
	-- moment along until every piece is there: no waiting in the white, user 2026-12-28); then his song is theirs until they wake up.
	local function power()
		dream.next = false
		character:SetAttribute(GearSkinConfig.NotBeforeAttribute, Workspace:GetServerTimeNow() + 5.5)
		DreamBody.power(player)
		GearService.redress(player)
		tell(player, "Power")
		if wait_(D.PowerCharge) then
			if wait_(D.PowerSeconds, answered) then
				character:SetAttribute("SetThemeSince", Workspace:GetServerTimeNow())
				character:SetAttribute("SetTheme", D.PowerTheme)
			end
		end
	end

	-- Whatever scene still runs on them is over: the dream is.
	local function calm()
		character:SetAttribute(GearSkinConfig.NotBeforeAttribute, nil)
		CelebrationService.stop(character)
		for _, name in ipairs({ "ActedMove", "ActedRise", "ActedArrived", "ActedSteps", "MeetQuickSetup" }) do
			character:SetAttribute(name, nil)
		end
		MeetEntrance.endTheme(character)
	end

	-- One lift at the bar, like a meet's, for the `number`th time. Returns whether it was good (nil: the dream is over, or the lift
	-- could not start), and which part of it was missed.
	local function lift(entry: TutorialConfig.DreamLift, kg: number, number: number): (boolean?, number?)
		local name = entry.lift
		-- (no way in for the Golden King: he already stands at the bar, user 2026-12-26)
		local approach = MeetLiftAnimation.approachFor(rack, name)
		if approach then
			standAt(character, approach, true)
		end
		local handle = MeetLiftAnimation.begin(character, rack, name)
		dream.handle = handle
		if name ~= "Deadlift" then
			bar("BarRack", MeetLiftAnimation.unrackSoundIn(handle))
		end
		if not wait_(MeetLiftAnimation.unrack(handle)) then
			return nil
		end
		local commands = LocalMeetConfig.RefereeCommands[name]
		command(commands.phases[1])
		local verdict: string? = nil
		local failedPart = 1
		tell(player, "Lifting", { lift = name })
		local ok, problem = LiftAttemptService.startServerAttempt(player, name, kg, function(result)
			verdict = result
		end, function(event: string, index: number, _count: number, seconds: number?, passed: boolean?)
			if event == "start" then
				failedPart = index
				MeetLiftAnimation.phase(handle, index, seconds, false)
				if index > 1 then
					command(commands.phases[index])
				end
			elseif passed then
				MeetLiftAnimation.progress(handle, index, 1)
			end
		end, helpFor(number))
		if not ok then
			warn("[TutorialDream] the lift could not start: " .. tostring(problem))
			MeetLiftAnimation.stop(handle)
			dream.handle = nil
			standAt(character, platform.liftSpot, true)
			return nil
		end
		if not wait_(LIFT_SECONDS, function()
			return verdict ~= nil
		end) then
			return nil
		end
		local good = verdict == "GoodLift"
		local fail = if good then nil else StationAnimationConfig.failFor(name, failedPart, PlayerDataService.getFailStyle(player, number))
		local finishSeconds = MeetLiftAnimation.finish(handle, good, fail)
		local cue = MeetSoundConfig.endOfLiftCue(name, good, failedPart, entry.shownKg)
		if good then
			command(commands.good, if commands.goodAtLockout then LocalMeetConfig.DownAtLockoutSeconds else finishSeconds)
		end
		if good and name == "Deadlift" then
			bar(cue, finishSeconds)
		elseif fail then
			bar(cue, fail.release + MeetSoundConfig.fallSeconds(name, failedPart))
		end
		local last = name == "Deadlift"
		LocalMeetVenue.setLights(platform, if good then { "White", "White", "White" } else { "Red", "Red", "Red" })
		if good then
			best[name] = entry.shownKg
		end
		screens({ string.upper(name), string.format("%d KG", entry.shownKg), if good then "GOOD LIFT" else "NO LIFT" }, if good then "good" else "bad")
		tell(player, "Result", { lift = name, good = good, won = good and last })
		if not wait_(if fail then fail.length else finishSeconds) then
			return nil
		end
		if good then
			local racked, clear = MeetLiftAnimation.rerack(handle)
			if not last then
				bar("BarRack", racked + MeetSoundConfig.RackGlideSeconds)
			end
			if not wait_(clear) then
				return nil
			end
		elseif not wait_(MeetLiftAnimation.getUp(handle)) then
			return nil
		end
		MeetLiftAnimation.stop(handle)
		dream.handle = nil
		standAt(character, platform.liftSpot, true)
		return good, failedPart
	end

	LiftAttemptService.setFreeAttemptsBlocked(player, true)
	player:SetAttribute(LocalMeetConfig.PlatformAttribute, nil)
	LocalMeetVenue.staffPlatform(platform)
	-- (the Gym Owner himself is on the player's own screen, World/DreamScene; their coach's double would stand beside him)
	for _, name in ipairs({ "Coach", "ChalkStand" }) do
		local extra = platform.staff:FindFirstChild(name)
		if extra then
			extra:Destroy()
		end
	end
	LocalMeetVenue.staffFor(platform, nil)
	LocalMeetVenue.rackFor(platform, D.Lifts[1].lift, character)
	LocalMeetVenue.loadBar(platform, D.Lifts[1].shownKg)
	screens({ "ON THE PLATFORM" })
	standAt(character, CFrame.lookAt(place.way[1], place.way[2]), true)
	-- (the loading screen stays up meanwhile: their dream is still "Coming")
	dream.next = false
	local fetchedFrom, askedAt = os.clock(), -math.huge
	while not awakeNow() and not dream.next and os.clock() - fetchedFrom < FETCH_MOST do
		if os.clock() - askedAt >= FETCH_EVERY then
			askedAt = os.clock()
			tell(player, "Fetch", { spot = platform.liftSpot.Position })
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(platform.liftSpot.Position, STREAM_SECONDS)
				end)
			end)
		end
		task.wait(0.05)
	end
	local cameThrough = dream.next
	dream.next = false
	if still() and not cameThrough then
		warn(string.format("[TutorialDream] the hall never came to %s's screen: no dream", player.Name))
		LocalMeetVenue.showLifter(platform, nil)
		DreamHall.give(place)
		dreams[player] = nil
		selfHolder:Destroy()
		LiftAttemptService.setFreeAttemptsBlocked(player, false)
		landAt(player, character, frontOfGym(character))
		return false
	end
	-- (a server just started is still dressing the Gym Owner: the player's screen stays shut till he can stand there)
	local figures = ReplicatedStorage:FindFirstChild(CoachingConfig.FiguresFolder)
	local owner = figures and figures:FindFirstChild(CoachingConfig.OwnerId)
	local waitedFrom = os.clock()
	while still() and os.clock() - waitedFrom < OWNER_WAIT_SECONDS and (owner == nil or owner:FindFirstChild(ClothesConfig.FolderName) == nil) do
		task.wait(0.25)
		figures = ReplicatedStorage:FindFirstChild(CoachingConfig.FiguresFolder)
		owner = figures and figures:FindFirstChild(CoachingConfig.OwnerId)
	end
	tell(player, "Intro", { hall = place.hall, rack = rack, way = place.way, liftSpot = platform.liftSpot, owner = place.ownerSpot, tour = place.tour })
	player:SetAttribute(TutorialConfig.DreamAttribute, "Ready")
	heard("The dream")

	-- (their own body and clothes first: they may skip at any time. Then the last lift's gear, while they lift the others)
	task.spawn(function()
		local from = os.clock()
		if LifterBodyService.ownFigure(player, selfHolder) then
			print(string.format("[TutorialDream] %s's own body stands ready after %.1f s", player.Name, os.clock() - from))
		end
		if not awakeNow() then
			LifterBodyService.makeAhead(player, D.PowerWorn)
		end
	end)

	if wait_(D.IntroSeconds, answered) then
		standAt(character, platform.liftSpot, true)
		for number, entry in ipairs(D.Lifts) do
			local kg = weightFor(player, entry.lift)
			local good = false
			if entry.power then
				LocalMeetVenue.setLights(platform, nil)
				LocalMeetVenue.rackFor(platform, entry.lift, character)
				LocalMeetVenue.loadBar(platform, entry.shownKg)
				power()
			end
			local try, missed, troubles = 1, nil :: number?, 0
			while not good and kg ~= nil and not awakeNow() do
				LocalMeetVenue.setLights(platform, nil)
				LocalMeetVenue.rackFor(platform, entry.lift, character)
				LocalMeetVenue.loadBar(platform, entry.shownKg)
				screens({ string.upper(entry.lift), string.format("%d KG", entry.shownKg) })
				dream.next = false
				tell(player, "Ready", { lift = entry.lift, shownKg = entry.shownKg, says = entry.says, again = try > 1, missed = missed, number = number })
				if not wait_(math.huge, answered) then
					break
				end
				local result, part = lift(entry, kg, try)
				if result == nil then
					-- (a lift that will not start is a fault of the game's, not theirs: they are not kept here for it)
					troubles += 1
					if troubles >= 3 or not wait_(1) then
						break
					end
				else
					good, missed = result, part
					try += 1
				end
			end
			if awakeNow() then
				break
			end
			heard(entry.lift)
			if number == #D.Lifts and good then
				standAt(character, platform.liftSpot, true)
				tell(player, "Won")
				CelebrationService.play(character, entry.celebration, player, false)
				wait_(D.WinSeconds)
			elseif good then
				celebrate(entry)
			end
		end
	end

	-- Waking up: white on their screen first, then everything changes behind it.
	calm()
	if not still() then
		if dream.handle then
			MeetLiftAnimation.stop(dream.handle)
		end
		dreams[player] = nil
		selfHolder:Destroy()
		LocalMeetVenue.showLifter(platform, nil)
		DreamHall.give(place)
		if player.Parent then
			LiftAttemptService.setFreeAttemptsBlocked(player, false)
		end
		return false, player.Parent ~= nil and not dream.skipped
	end
	dream.next, dream.skipped = false, false
	tell(player, "Wake")
	task.wait(0.8)
	if dream.handle then
		MeetLiftAnimation.stop(dream.handle)
		dream.handle = nil
	end
	standAt(character, platform.liftSpot, true)
	local from = os.clock()
	DreamBody.wake(player)
	if not LifterBodyService.regrow(player, true) then
		warn("[TutorialDream] " .. player.Name .. " could not get their own body back in place")
	end
	while still() and not dressed(player, character) and os.clock() - from < 12 do
		task.wait(0.1)
	end
	print(string.format("[TutorialDream] %s back in their own body in %.1f s", player.Name, os.clock() - from))
	tell(player, "Awake")
	local home = frontOfGym(character)
	local spot = home.Position
	pcall(function()
		player:RequestStreamAroundAsync(spot, STREAM_SECONDS)
	end)
	wait_(D.WakeSeconds, answered)
	selfHolder:Destroy()
	-- (whoever has a new character by now too: they wake up in front of the gym all the same)
	local now = player.Character
	if now then
		landAt(player, now, home)
		-- (and they are really there: a slow device can still send where they were a moment ago)
		task.spawn(function()
			for _ = 1, 4 do
				task.wait(0.75)
				local root = if player.Character == now then rootOf(now) else nil
				if root == nil then
					return
				elseif (root.Position - spot).Magnitude > 400 then
					warn("[TutorialDream] " .. player.Name .. " was not in front of the gym: brought there again")
					landAt(player, now, home)
				end
			end
		end)
	end
	LocalMeetVenue.showLifter(platform, nil)
	DreamHall.give(place)
	dreams[player] = nil
	if player.Parent then
		LiftAttemptService.setFreeAttemptsBlocked(player, false)
		player:SetAttribute(TutorialConfig.DreamAttribute, nil)
		tell(player, "Gym")
	end
	return player.Parent ~= nil
end

function TutorialDream.start()
	if remote then
		return
	end
	local made = Instance.new("RemoteEvent")
	made.Name = TutorialConfig.DreamRemoteName
	made.Parent = ReplicatedStorage
	remote = made
	Players.PlayerRemoving:Connect(function(player)
		dreams[player] = nil
	end)
end

return TutorialDream
