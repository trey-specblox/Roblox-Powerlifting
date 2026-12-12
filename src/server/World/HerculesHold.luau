--!strict
--[[
	HerculesHold
	Server / World

	The Hercules Hold on the strongman beach (user 2026-12-07, GAME_DESIGN §45; study References/Hercules Hold
	Study.md). Builds the two rigs and the board, and runs every hold.

	THE RIGS (HerculesHoldConfig.Rigs): the players' rig and the rare NPC's bigger, darker rig FACE EACH OTHER across
	the sand. The NPC's rig has chalk on its mat, a heap of chain by each column and two spotlights; players cannot use
	it (RareStrongman holds it while he is here). Each rig is a Model tagged HerculesRig with attributes:
		Kind       "Player" | "Npc"
		State      "Down" (columns fallen on the sandbags) | "Rising" | "Holding" | "Falling"
		StartedAt  workspace:GetServerTimeNow() when the state began
		Scale      1 / 1.25
	and an ObjectValue "Holder" (the holding character, or nil). Every client moves the columns, chains and handles
	from these (client HerculesHoldRigs); the server only places them once, fallen.

	A HOLD: hold E at the players' rig. The lifter is set on the mat facing the front, anchored, in the hold animation;
	the columns swing up (RiseSeconds, chains rattle), then the checks start: one very hard timing check after another,
	always at 105% for everyone (no technique, so the board is fair), sent AheadCount ahead so the next starts the
	instant one is hit: NO pause and NO "good lift" screen (user). The first miss (or a check left to run out, or
	leaving) ends it: the columns fall (thud), the server's time goes on the board (best per player), and the lifter
	steps off.

	SECURITY: the server builds every check (its own Random), judges every press with SkillCheckGrade, and keeps the
	time. A press may not claim more time than really passed since its check began (PressToleranceSeconds), and the
	run's total can never be longer than the server's own clock. No rewards (user: "Leaderboard only").
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local HerculesHoldConfig = require(ConfigFolder:WaitForChild("HerculesHoldConfig"))
local MuscleMoveAnimations = require(ConfigFolder:WaitForChild("MuscleMoveAnimations"))
local HerculesHoldRemotes = require(Shared:WaitForChild("World"):WaitForChild("HerculesHoldRemotes"))
local HerculesHoldPose = require(Shared:WaitForChild("World"):WaitForChild("HerculesHoldPose"))
local SkillCheckChallenge = require(Shared:WaitForChild("Lifting"):WaitForChild("SkillCheckChallenge"))
local SkillCheckGrade = require(Shared:WaitForChild("Lifting"):WaitForChild("SkillCheckGrade"))
local DifficultyResolver = require(Shared:WaitForChild("Difficulty"):WaitForChild("DifficultyResolver"))

local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local ChampionStatue = require(script.Parent:WaitForChild("ChampionStatue"))
local LeaderboardScreen = require(script.Parent:WaitForChild("LeaderboardScreen"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))
local TimedLeaderboard = require(script.Parent:WaitForChild("TimedLeaderboard"))
local LiftAttemptService =
	require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))

local Cfg = HerculesHoldConfig
local M = Cfg.Model

local HerculesHold = {}

type Run = {
	player: Player,
	runId: number,
	rig: Model,
	stage: string, -- "Rising" | "Holding" | "Over"
	rng: Random,
	challenges: { [number]: any },
	nextIndex: number, -- the check waiting for its press
	sentUpTo: number,
	startClock: number, -- os.clock() when the first check began
	checkStart: number, -- os.clock() estimate of when the waiting check began
	track: AnimationTrack?,
	anchored: BasePart?,
}

local remotes: HerculesHoldRemotes.RemoteSet
local rigs: { [string]: Model } = {}
local rigFrames: { [string]: CFrame } = {}
local runs: { [Player]: Run } = {}
local runCounter = 0
local bests: { [number]: number } = {}
local board: TimedLeaderboard.Leaderboard
local boardScreen: LeaderboardScreen.Handle? = nil
local championSpot: ChampionStatue.Spot? = nil -- (the board's number 1, dancing beside it)
local sounds: { [string]: Sound } = {}
local built = false

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- ------------------------------------------------------------------------------------------- building

local function beachSpot(across: number, out: number): (Vector3, Vector3, Vector3)
	local sb = CampusConfig.StrongmanBeach
	local a = math.rad(sb.angle)
	local outDir = Vector3.new(math.sin(a), 0, math.cos(a))
	local middle = CampusConfig.Ring.centre + outDir * sb.radius
	local acrossDir = Vector3.new(-outDir.Z, 0, outDir.X) -- to the right looking out to sea
	local sand = CampusConfig.Ground.heights.sand
	return Vector3.new(middle.X, sand, middle.Z) + acrossDir * across + outDir * out, outDir, acrossDir
end

local function hiddenBlock(parent: Instance, name: string, cf: CFrame, size: Vector3)
	local block = Instance.new("Part")
	block.Name = name
	block.Anchored = true
	block.Transparency = 1
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = false
	block.Size = size
	block.CFrame = cf
	block.Parent = parent
end

local function placeCopy(parent: Instance, item: string, colourway: number, name: string, scale: number): Model?
	local copy = RoomProps.propCopy(item, colourway)
	if copy == nil then
		warn("[HerculesHold] model piece missing: " .. item)
		return nil
	end
	if scale ~= 1 then
		copy:ScaleTo(scale)
	end
	copy.Name = name
	copy.Parent = parent
	return copy
end

local function makeSound(parent: Instance, key: string, looped: boolean): Sound
	local spec = Cfg.Sounds[key]
	local sound = Instance.new("Sound")
	sound.Name = "Hercules" .. key
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.Looped = looped
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = 110
	sound.Parent = parent
	return sound
end

local function buildRig(folder: Folder, kind: string): Model?
	local spec = Cfg.Rigs[kind]
	local spot, outDir, acrossDir = beachSpot(spec.across, spec.out)
	local front = if spec.faceOut then outDir else -outDir
	local rigCF = CFrame.lookAt(spot, spot + front)
	local scale = spec.scale

	local rig = Instance.new("Model")
	rig.Name = "HerculesRig_" .. kind
	rig:SetAttribute("Kind", kind)
	rig:SetAttribute("State", "Down")
	rig:SetAttribute("StartedAt", 0)
	rig:SetAttribute("Scale", scale)
	local holder = Instance.new("ObjectValue")
	holder.Name = "Holder"
	holder.Parent = rig

	local base = placeCopy(rig, "HerculesBase", spec.colourway, "Base", scale)
	if base == nil then
		return nil
	end
	base:PivotTo(rigCF)
	-- The stage you walk on (the mesh is decor): one hidden block.
	hiddenBlock(rig, "StageCollider", rigCF * CFrame.new(0, M.deckHeight * scale / 2, 0),
		Vector3.new(34, M.deckHeight, 10) * scale)

	-- The columns, fallen on the sandbags (the clients take over at once).
	for _, side in ipairs({ -1, 1 }) do
		local column = placeCopy(rig, "HerculesPillar", spec.colourway, if side < 0 then "ColumnL" else "ColumnR", scale)
		if column then
			local eye = column:FindFirstChild("HerculesPillar_Eye", true) :: BasePart?
			local eyeLocal = if eye then column:GetPivot():PointToObjectSpace(eye.Position) else Vector3.new(1, 5, 0)
			local turn = HerculesHoldPose.eyeTurn(eyeLocal, side)
			column:SetAttribute("Side", side)
			column:SetAttribute("Turn", turn)
			-- The eye in the TURNED column's space, for the chain (the client reads it).
			column:SetAttribute("EyeLocal", CFrame.Angles(0, math.rad(turn), 0):PointToObjectSpace(eyeLocal))
			column:PivotTo(HerculesHoldPose.column(rigCF, scale, side, M.fallenDegrees, turn))
		end
		local handle = placeCopy(rig, "HerculesHandle", spec.colourway, if side < 0 then "HandleL" else "HandleR", scale)
		if handle then
			handle:PivotTo(rigCF * CFrame.new(side * 3.2 * scale, M.deckHeight * scale + 0.15, 1.2 * scale)
				* CFrame.Angles(0, 0, math.rad(90)))
		end
		local chain = placeCopy(rig, "HerculesChain", spec.colourway, if side < 0 then "ChainL" else "ChainR", scale)
		if chain then
			chain:PivotTo(rigCF * CFrame.new(side * 5 * scale, M.deckHeight * scale + 0.1, 1.2 * scale))
		end
	end

	if kind == "Npc" then
		-- What marks his rig as special: chalk on the mat, chain heaped by each column, two spotlights on him.
		local chalk = placeCopy(rig, "HerculesChalk", 1, "Chalk", scale)
		if chalk then
			chalk:PivotTo(rigCF * CFrame.new(0, M.deckHeight * scale + 0.11, 0))
		end
		for _, side in ipairs({ -1, 1 }) do
			local pile = placeCopy(rig, "HerculesChainPile", spec.colourway, "ChainPile", scale)
			if pile then
				pile:PivotTo(rigCF * CFrame.new(side * (M.hingeX - 2.6) * scale, M.deckHeight * scale + 0.06, 2.6 * scale)
					* CFrame.Angles(0, side * 0.7, 0))
			end
			local spotModel = placeCopy(rig, "HerculesSpot", 1, "Spotlight", 1)
			if spotModel then
				local at = rigCF * CFrame.new(side * 9 * scale, 0, -12 * scale)
				local target = rigCF * Vector3.new(0, 0, 0)
				spotModel:PivotTo(CFrame.lookAt(at.Position, Vector3.new(target.X, at.Position.Y, target.Z)))
				local lamp = spotModel:FindFirstChild("HerculesSpot_Lamp", true) :: BasePart?
				if lamp then
					local beam = Instance.new("SpotLight")
					beam.Face = Enum.NormalId.Front
					beam.Range = 34
					beam.Angle = 38
					beam.Brightness = 3
					beam.Shadows = false
					beam.Color = Color3.fromRGB(255, 240, 214)
					-- Aim at the lifter: the lamp's front may not face him, so a small aimed part carries the light.
					local aim = Instance.new("Part")
					aim.Name = "SpotAim"
					aim.Anchored = true
					aim.CanCollide = false
					aim.CanQuery = false
					aim.CanTouch = false
					aim.CastShadow = false
					aim.Transparency = 1
					aim.Size = Vector3.new(0.2, 0.2, 0.2)
					aim.CFrame = CFrame.lookAt(lamp.Position, (rigCF * CFrame.new(0, 4 * scale, 0)).Position)
					aim.Parent = spotModel
					beam.Parent = aim
				end
				hiddenBlock(rig, "SpotCollider", spotModel:GetBoundingBox(), Vector3.new(2.2, 6.8, 2.2))
			end
		end
	end

	rig.Parent = folder
	CollectionService:AddTag(rig, Cfg.RigTag)
	rigs[kind] = rig
	rigFrames[kind] = rigCF
	return rig
end

local function buildBoard(folder: Folder)
	local spec = Cfg.Leaderboard
	local spot, _, acrossDir = beachSpot(spec.across, spec.out)
	local face = -acrossDir -- toward the gap between the rigs
	local copy = RoomProps.propCopy("ClassBoard", 1)
	if copy == nil then
		return
	end
	copy.Name = "HerculesBoard"
	-- (THE GAME'S OWN LOOK, user 2026-12-07 on this board: "its too bland ... styleize the leaderboard in a way that our
	-- game is styled. Make sure its standing tho": the standing board stays, but this copy of the Community Centre's
	-- cream-and-brick board is recoloured to the game's navy, dark steel and yellow)
	LeaderboardScreen.dressBoard(copy)
	copy:PivotTo(CFrame.lookAt(spot, spot + face))
	copy.Parent = folder
	local box, size = copy:GetBoundingBox()
	hiddenBlock(folder, "HerculesBoardCollider", box, size)
	local screen = copy:FindFirstChild("ClassBoard_Screen", true) :: BasePart?
	if screen then
		boardScreen = LeaderboardScreen.build(screen, StyledScreen.faceToward(screen, face), {
			title = spec.header,
			subtitle = spec.subtitle,
			footer = spec.footer,
			rows = spec.TopCount,
			mark = "star",
		})
	end
	-- The board's number 1, dancing on a podium beside it (user 2026-12-08: "I want all the leaderboards to have the
	-- number 1 persons Roblox character to be shown ... a basic dance"): the Champions Walk's one-person podium,
	-- `spec.champion.aside` studs along the board from its middle (clear of its post), facing the same way.
	local podium = RoomProps.propCopy("SinglePodium", 1)
	if podium then
		local base = CFrame.lookAt(spot, spot + face) * CFrame.new(spec.champion.aside, 0, spec.champion.forward)
		podium.Name = "HerculesChampionPodium"
		podium:PivotTo(base)
		podium.Parent = folder
		local pbox, psize = podium:GetBoundingBox()
		hiddenBlock(folder, "HerculesChampionPodiumCollider", pbox, psize)
		championSpot = ChampionStatue.spot(folder, "HerculesChampion", base * CFrame.new(0, spec.champion.top, 0), { dance = 2 })
	end
end

-- The board's rows, best first: who (their headshot and name come from the id) and their time.
local function boardRows(entries: { TimedLeaderboard.Entry }): { LeaderboardScreen.Row }
	local rows: { LeaderboardScreen.Row } = {}
	for _, entry in ipairs(entries) do
		table.insert(rows, {
			userId = entry.userId,
			name = board.nameOf(entry.userId) or ("Player " .. entry.userId),
			value = board.formatTime(entry.ticks),
		})
	end
	return rows
end

-- ------------------------------------------------------------------------------------------- the checks

local function newChallenge(run: Run): any
	local percent = Cfg.IntensityPercent
	local difficulty = DifficultyResolver.resolve({
		attemptWeight = percent,
		forecastedMax = 100,
		techniqueStat = Cfg.TechniqueStat,
	})
	local challenge = SkillCheckChallenge.build(Cfg.PhaseName, difficulty, {
		attemptWeightKg = 0,
		forecastedMaxKg = 0,
	}, run.rng) :: any
	challenge.displayName = Cfg.DisplayName
	challenge.phase = "HerculesHold" -- (only the colour reads it on the client: not a lift, so the UI's yellow)
	challenge.detailText = string.format("HERCULES HOLD  -  %d%%", percent)
	return challenge
end

local function sendUpTo(run: Run, index: number)
	while run.sentUpTo < index do
		run.sentUpTo += 1
		local challenge = newChallenge(run)
		run.challenges[run.sentUpTo] = challenge
		remotes.next:FireClient(run.player, run.runId, run.sentUpTo, challenge)
	end
end

local function setState(rig: Model, state: string, holderModel: Model?)
	rig:SetAttribute("State", state)
	rig:SetAttribute("StartedAt", serverNow())
	local holder = rig:FindFirstChild("Holder") :: ObjectValue?
	if holder and holderModel ~= nil then
		holder.Value = holderModel
	elseif holder and state == "Down" then
		holder.Value = nil
	end
end

local function rankOf(userId: number): number?
	for index, entry in ipairs(board.entries("AllTime")) do
		if entry.userId == userId then
			return index
		end
	end
	return nil
end

local function release(run: Run)
	local player = run.player
	if run.track then
		run.track:Stop(0.3)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
	end
	if run.anchored and run.anchored.Parent then
		run.anchored.Anchored = false
	end
	if runs[player] == run then
		runs[player] = nil
	end
	setState(run.rig, "Down", nil)
end

local function endRun(run: Run, seconds: number?)
	if run.stage == "Over" then
		return
	end
	local wasHolding = run.stage == "Holding"
	run.stage = "Over"
	local rig = run.rig
	local strain = sounds.Strain
	if strain then
		strain:Stop()
	end
	if not wasHolding or seconds == nil then
		release(run)
		return
	end
	setState(rig, "Falling", nil)
	-- The let-go: arms dragged out as the columns tip, then down.
	local character = run.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		if run.track then
			run.track:Stop(0.1)
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = MuscleMoveAnimations.swap(character, Cfg.Animations.Drop)
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok and track then
			track.Looped = false
			track:Play(0.1)
			run.track = track
		end
	end
	task.delay(Cfg.FallSeconds * 0.85, function()
		if sounds.Fall then
			sounds.Fall:Play()
		end
	end)

	local time = math.clamp(seconds, 0, Cfg.MaxRunSeconds)
	local userId = run.player.UserId
	local best = math.max(bests[userId] or 0, time)
	bests[userId] = best
	board.submit(userId, run.player.Name, time)
	task.delay(0.4, function()
		-- (after the save has had a moment to merge into the shown board)
		remotes.result:FireClient(run.player, run.runId, time, best, rankOf(userId))
	end)
	task.delay(Cfg.ResultSeconds, function()
		release(run)
	end)
end

local function failNow(run: Run, failingPress: number?)
	if run.stage ~= "Holding" then
		endRun(run, nil)
		return
	end
	local now = os.clock()
	local challenge = run.challenges[run.nextIndex]
	local lastBit = failingPress or (if challenge then challenge.timeoutSeconds else 0)
	local seconds = (run.checkStart - run.startClock) + lastBit
	seconds = math.min(seconds, now - run.startClock) -- never longer than really passed
	endRun(run, math.max(seconds, 0))
end

-- The watchdog: a check whose press never came (the client stopped answering) ends the run.
local function watch(run: Run, index: number)
	local challenge = run.challenges[index]
	if challenge == nil then
		return
	end
	local wait = (run.checkStart + challenge.timeoutSeconds + Cfg.PressToleranceSeconds + 0.75) - os.clock()
	task.delay(math.max(wait, 0), function()
		if run.stage == "Holding" and run.nextIndex == index and runs[run.player] == run then
			failNow(run, nil)
		end
	end)
end

local function onPress(player: Player, runId: any, index: any, pressTime: any)
	if typeof(runId) ~= "number" or typeof(index) ~= "number" then
		return
	end
	local run = runs[player]
	if run == nil or run.stage ~= "Holding" or runId ~= run.runId or index ~= run.nextIndex then
		return
	end
	if pressTime ~= nil and (typeof(pressTime) ~= "number" or pressTime ~= pressTime or pressTime < 0) then
		pressTime = nil
	end
	local challenge = run.challenges[index]
	if challenge == nil then
		return
	end
	local now = os.clock()
	-- A press may not claim more time than really passed since its check began.
	if pressTime ~= nil and pressTime > (now - run.checkStart) + Cfg.PressToleranceSeconds then
		failNow(run, nil)
		return
	end
	local result = SkillCheckGrade.evaluate(challenge, pressTime)
	if not result.passed then
		failNow(run, pressTime)
		return
	end
	-- The next check began on the client the moment this one was hit.
	run.checkStart = math.min(run.checkStart + (pressTime :: number), now)
	run.challenges[index] = nil
	run.nextIndex += 1
	sendUpTo(run, run.nextIndex + Cfg.AheadCount - 1)
	watch(run, run.nextIndex)
end

-- ------------------------------------------------------------------------------------------- starting a hold

local function canStart(player: Player, rig: Model): (boolean, BasePart?, Humanoid?)
	if runs[player] or rig:GetAttribute("State") ~= "Down" then
		return false, nil, nil
	end
	if LiftAttemptService.isAttemptActive(player) then
		return false, nil, nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.Health <= 0 then
		return false, nil, nil
	end
	return true, root, humanoid
end

local function startHold(player: Player)
	local rig = rigs.Player
	if rig == nil then
		return
	end
	local ok, root, humanoid = canStart(player, rig)
	if not ok or root == nil or humanoid == nil then
		return
	end
	runCounter += 1
	local run: Run = {
		player = player,
		runId = runCounter,
		rig = rig,
		stage = "Rising",
		rng = Random.new(),
		challenges = {},
		nextIndex = 1,
		sentUpTo = 0,
		startClock = 0,
		checkStart = 0,
		track = nil,
		anchored = root,
	}
	runs[player] = run

	local scale = rig:GetAttribute("Scale") :: number
	local rigCF = rigFrames.Player
	local rootAbove = humanoid.HipHeight + root.Size.Y / 2
	humanoid.AutoRotate = false
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = HerculesHoldPose.stand(rigCF, scale, rootAbove)

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = MuscleMoveAnimations.swap(humanoid.Parent, Cfg.Animations.Hold)
		local loaded, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if loaded and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.25)
			run.track = track
		end
	end

	setState(rig, "Rising", player.Character)
	if sounds.Chain then
		sounds.Chain:Play()
	end
	remotes.begin:FireClient(player, { runId = run.runId, riseSeconds = Cfg.RiseSeconds, rig = rig })

	task.delay(Cfg.RiseSeconds, function()
		if runs[player] ~= run or run.stage ~= "Rising" then
			return
		end
		run.stage = "Holding"
		setState(rig, "Holding", player.Character)
		if sounds.Strain then
			sounds.Strain:Play()
		end
		run.startClock = os.clock()
		run.checkStart = run.startClock
		sendUpTo(run, Cfg.AheadCount)
		watch(run, 1)
	end)
end

-- ------------------------------------------------------------------------------------------- the NPC's rig

-- For RareStrongman: his rig's frame, scale and model, or nil before the beach is built.
function HerculesHold.npcRig(): (Model?, CFrame?, number)
	local rig = rigs.Npc
	return rig, rigFrames.Npc, if rig then (rig:GetAttribute("Scale") :: number) else 1
end

-- RareStrongman takes (`holder` = his model) or leaves (`holder` nil) his rig: the columns rise or fall.
function HerculesHold.setNpcHolder(holder: Model?)
	local rig = rigs.Npc
	if rig == nil then
		return
	end
	if holder then
		setState(rig, "Holding", holder)
	else
		setState(rig, "Falling", nil)
		task.delay(Cfg.FallSeconds + 0.2, function()
			if rig:GetAttribute("State") == "Falling" then
				setState(rig, "Down", nil)
			end
		end)
	end
end

-- ------------------------------------------------------------------------------------------- start

function HerculesHold.start()
	if built then
		return
	end
	built = true
	remotes = HerculesHoldRemotes.createOnServer(ReplicatedStorage)

	local existing = Workspace:FindFirstChild("HerculesHold")
	if existing then
		existing:Destroy() -- (only ever our own folder)
	end
	local folder = Instance.new("Folder")
	folder.Name = "HerculesHold"

	local playerRig = buildRig(folder, "Player")
	buildRig(folder, "Npc")
	buildBoard(folder)
	folder.Parent = Workspace

	if playerRig then
		local soundHost = playerRig:FindFirstChild("StageCollider") :: BasePart?
		if soundHost then
			sounds.Fall = makeSound(soundHost, "Fall", false)
			sounds.Chain = makeSound(soundHost, "Chain", false)
			sounds.Strain = makeSound(soundHost, "Strain", true)
		end
		-- Hold E on the mat to start.
		local anchorPart = Instance.new("Part")
		anchorPart.Name = "HoldPrompt"
		anchorPart.Anchored = true
		anchorPart.CanCollide = false
		anchorPart.CanQuery = false
		anchorPart.CanTouch = false
		anchorPart.Transparency = 1
		anchorPart.Size = Vector3.new(1, 1, 1)
		anchorPart.CFrame = rigFrames.Player * CFrame.new(0, M.deckHeight + 3, 0)
		anchorPart.Parent = playerRig
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "HerculesHoldPrompt"
		prompt.ActionText = "Hercules Hold"
		prompt.ObjectText = "Hold the columns"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = Cfg.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = anchorPart
		prompt.Triggered:Connect(startHold)
		-- Only while nobody holds it.
		playerRig:GetAttributeChangedSignal("State"):Connect(function()
			prompt.Enabled = playerRig:GetAttribute("State") == "Down"
		end)
	end

	remotes.press.OnServerEvent:Connect(onPress)
	remotes.leave.OnServerEvent:Connect(function(player)
		local run = runs[player]
		if run then
			failNow(run, nil)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local run = runs[player]
		if run then
			run.stage = "Over"
			if sounds.Strain then
				sounds.Strain:Stop()
			end
			release(run)
		end
		bests[player.UserId] = nil
	end)
	-- A lifter who dies or respawns mid-hold drops it.
	RunService.Heartbeat:Connect(function()
		for player, run in pairs(runs) do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if run.stage ~= "Over" and (humanoid == nil or humanoid.Health <= 0 or run.anchored == nil
				or not run.anchored:IsDescendantOf(Workspace)) then
				failNow(run, nil)
			end
		end
	end)

	board = TimedLeaderboard.new({
		name = "HerculesHoldLeaderboard",
		settings = Cfg.Leaderboard,
		maxSeconds = Cfg.MaxRunSeconds,
		boards = { "AllTime" },
		onUpdate = function(_board: string, entries: { TimedLeaderboard.Entry })
			if boardScreen then
				boardScreen.setRows(boardRows(entries))
			end
			if championSpot then
				championSpot.set(if entries[1] then entries[1].userId else nil)
			end
		end,
	})
	board.start()
end

return HerculesHold
