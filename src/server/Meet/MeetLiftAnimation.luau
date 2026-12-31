--!strict
--[[
	MeetLiftAnimation
	Server / Meet

	The lift on the platform (GAME_DESIGN.md §37.5, user 2026-11-01: "I should
	be doing the lifts"). The meet's rack faces the entrance, so the lifter
	walks straight in to it (approachFor) and is set up for the lift exactly as
	at a gym training rack (StationPoses), facing the rack and, through it, the
	head referee:
		Squat     under the bar; unrack, then step slowly back from the rack
		Bench     lying on the bench, head under the bar; unrack and get steady
		Deadlift  behind the bar on the floor; hinge down and set
	(unrack plays that part and says how long it takes; then the referee gives
	the start command.)
	With a published setup animation (StationAnimationConfig.Setups, user
	2026-11-08: "no walk up animation, no sitting down animation"), the lifter
	does all of that for real instead, from where the walk out ends: steps up to
	the bar, grips it, ducks under and walks it out (squat); turns, sits on the
	bench and lies back for the hand-off (bench); sets the feet and grips the floor
	bar (deadlift). The root part stands at the lift's spot all along (the walking
	is in the animation), and the bar stays in the J-cups until the unrack.
	The station rep animation (StationAnimationConfig) then plays ONE STAGE AT
	A TIME (StationAnimationConfig.MeetStages) instead of looping. Each minigame
	phase moves it through its stretch over that phase's time, then holds it:
	the first phase is the descent. After a good lift comes the finish (stand
	up, press, lower). The character itself is held still (anchored): no bobbing.

	Played by the SERVER, so everyone (the lifter too) sees the same lift, and
	the same code serves computer lifters. The character is marked with the
	attribute MeetLift = the lift and an ObjectValue MeetRack = the rack, so
	every client's StationPoseAnimator moves that rack's barbell with the
	lifter's hands. Visual only: nothing here decides a lift.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	:WaitForChild("StationAnimationConfig"))
local MuscleLiftAnimations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	:WaitForChild("MuscleLiftAnimations"))
local StationLayout = require(script.Parent.Parent:WaitForChild("Training"):WaitForChild("StationLayout"))
local ComputerLifters = require(script.Parent:WaitForChild("ComputerLifters"))

local CelebrationRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meet"):WaitForChild("CelebrationRemotes"))

local MeetLiftAnimation = {}

local LIFT_ATTRIBUTE = "MeetLift"
local RACK_VALUE = "MeetRack"
-- While a missed lift plays: true until the bar leaves the hands, then false (StationPoseAnimator moves the bar).
local BAR_HELD_ATTRIBUTE = "MeetBarHeld"
-- The cross-fade from the held lift into its fail animation (long enough to read as the bar sinking back).
local FAIL_FADE_SECONDS = 0.5
-- The glide from one progress update to the next (they come about ten times a second).
local PROGRESS_GLIDE_SECONDS = 0.15
local FADE_SECONDS = 0.15
-- A missed bench's getting up (getUp): from this long after the re-rack's bar is in the J-cups (his hands off it),
-- blended in over this long from the fail's last pose.
local GET_UP_AFTER_RACKED_SECONDS = 0.35
local GET_UP_FADE_SECONDS = 0.35
-- Face up, head toward the rack (+Z), feet toward the open front (as StationPoses lies a lifter on the bench).
local LYING = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis)
-- Facing the rack (rack-local +Z), as every lift at a gym rack does.
local FACING_RACK = CFrame.Angles(0, math.pi, 0)
-- The squat: under the bar at this rack-local Z, then the walk-out, step by step, to WALKOUT_Z.
local SQUAT_UNDER_Z = -0.4
local WALKOUT_Z = -1.6
local WALKOUT_STEPS = 3
local WALKOUT_SECONDS = 2.4
-- Holding the bar before the walk-out (unracked), the bench's "get steady", and settling into the squat stance.
local UNRACK_HOLD_SECONDS = 0.8
local BENCH_STEADY_SECONDS = 1.6
local SETTLE_SECONDS = 0.7
-- Putting a good lift's bar back (rerack): the walk in, the dip under it, and the step out, clear of its plates.
local RERACK_WALK_SECONDS = 1.2
local RERACK_DIP_SECONDS = 0.35
local RERACK_DIP_SHARE = 0.6
local RERACK_STEP_OUT_SECONDS = 0.6
local RERACK_STEP_OUT_STUDS = 2.2
local RERACK_BENCH_SECONDS = 0.6
-- Where the walk to the rack ends, rack-local Z, for each lift (then the setup takes over). With a setup animation
-- the bench's walk ends just past the foot of the bench (pad to -3.4), where the lifter turns round to sit on it.
local APPROACH_Z = { Squat = -1.2, Bench = -3.4 }
local SETUP_APPROACH_Z = { Squat = -1.2, Bench = -4.6 }
-- A lifter farther than this from where the setup starts (a warm-up rack's spot) walks there first.
local PRE_WALK_STUDS = 0.4
-- The setup's hand-over to the rep animation (both hold the same pose there), and a beat after it before the command.
local SETUP_HANDOVER_SECONDS = 0.15
local SETUP_SETTLE_SECONDS = 0.3

--[[
	Hands over from `old` to a track that has just started fading in: `old` stays at full weight for HANDOVER_HOLD_SECONDS
	first, then fades out over `fade`. Faded out at the same moment (the old way), a player's copy could show neither for a
	moment (the new one still loading, or the two fades a frame apart), and the standing idle came through: the arms swung
	down and back up mid-lift (Studio 2026-11-15; the user's "elbows and shoulders doing a full 360").
]]
local HANDOVER_HOLD_SECONDS = 0.4
local function holdThenStop(old: AnimationTrack?, fade: number)
	if old == nil then
		return
	end
	task.delay(HANDOVER_HOLD_SECONDS, function()
		if old.IsPlaying then
			old:Stop(fade)
		end
	end)
end

export type Handle = {
	character: Model,
	lift: string,
	track: AnimationTrack?,
	-- The fail animation, once a missed lift plays one.
	failTrack: AnimationTrack?,
	-- Bumped by every new stage, so an older stage's timer never stops a newer one.
	token: number,
	-- How far the running minigame has got at most (0..1): the lift never goes back down.
	reached: number,
	-- The setup animation while it plays (nil once the rep animation has taken over), and when the lifter is ready.
	setupTrack: AnimationTrack?,
	-- Ends the set-up now, wherever it is: on the lift's spot, the rep's pose on, the bar in the hands.
	endSetup: (() -> ())?,
	readyAt: number?,
	-- When the setup takes the bar out of the J-cups (os.clock()).
	barLeavesAt: number?,
	-- The re-rack animation while it plays (StationAnimationConfig.Reracks).
	rerackTrack: AnimationTrack?,
	-- The same, made ready while the lift runs: playing all but weightless, stood still on its first pose (readyRerack).
	rerackReady: AnimationTrack?,
	-- A sumo deadlift (StationAnimationConfig.Sumo).
	sumo: boolean?,
	-- A live muscle body's own lift set (MuscleLiftAnimations: its rep, set-up and re-rack fit its skeleton).
	muscle: MuscleLiftAnimations.Set?,
}

-- The lift's published setup animation, or nil.
local function setupOf(lift: string): StationAnimationConfig.Setup?
	local setup = StationAnimationConfig.Setups[lift]
	return if setup and setup.id ~= "" then setup else nil
end

--[[
	Whether `character` pulls SUMO on `lift` (GAME_DESIGN §40.5, 2026-11-28): a player whose saved deadlift style is
	"Sumo" (PlayerDataService checks Coach Sumo's bond still unlocks it); computer lifters pull conventional.
]]
local function pullsSumo(character: Model, lift: string): boolean
	if lift ~= "Deadlift" or StationAnimationConfig.Sumo.animationId == "" then
		return false
	end
	local player = Players:GetPlayerFromCharacter(character)
	if player == nil then
		return false
	end
	local PlayerDataService = require(script.Parent.Parent:WaitForChild("PlayerData"):WaitForChild("PlayerDataService") :: any)
	return PlayerDataService.getDeadliftStyle(player) == "Sumo"
end

local function animatorOf(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		local made = Instance.new("Animator")
		made.Parent = humanoid
		animator = made
	end
	return animator
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Height of the root part's centre above the floor when the character stands.
local function standingHeight(character: Model, root: BasePart): number
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType == Enum.HumanoidRigType.R6 then
		return 3
	end
	return humanoid.HipHeight + root.Size.Y / 2
end

-- Where the character is set up for `lift` at `rack`, in the world, or nil.
local function frameFor(character: Model, root: BasePart, rack: Model, lift: string): CFrame?
	local layout = StationLayout.of(rack)
	if layout == nil then
		return nil
	end
	local floor = StationLayout.floorFrame(rack)
	if lift == "Squat" then
		-- Under the bar in the J-cups, facing the rack (the walk-out comes after: unrack); with a setup animation,
		-- where its walk-out ends.
		local z = if setupOf("Squat") then WALKOUT_Z else SQUAT_UNDER_Z
		return floor * CFrame.new(0, standingHeight(character, root), z) * FACING_RACK
	elseif lift == "Deadlift" then
		-- Behind the floor bar, facing the rack, as at a gym rack.
		local _, standZ = StationLayout.deadliftZ(rack, layout)
		return floor * CFrame.new(0, standingHeight(character, root), standZ) * FACING_RACK
	elseif lift == "Bench" then
		local head = character:FindFirstChild("Head")
		local headUp = if head and head:IsA("BasePart") then root.CFrame:PointToObjectSpace(head.Position).Y else 1.5
		return floor * CFrame.new(0, layout.benchPadTop + root.Size.Z / 2, layout.benchHeadZ - headUp) * LYING
	end
	return nil
end

-- Moves the track from `from` to `to` over `seconds` and holds it there (`seconds` 0: straight to `to`).
local function stage(handle: Handle, from: number, to: number, seconds: number)
	handle.token += 1
	local token = handle.token
	local track = handle.track
	if track == nil then
		return
	end
	track.TimePosition = from
	if to <= from + 1e-3 or seconds <= 0 then
		track.TimePosition = to
		track:AdjustSpeed(0)
		return
	end
	track:AdjustSpeed((to - from) / seconds)
	task.delay(seconds, function()
		if handle.token == token and handle.track then
			handle.track:AdjustSpeed(0)
			handle.track.TimePosition = to
		end
	end)
end

-- The re-rack this lifter does after the lift, or nil (the deadlift; a muscle body without its own: the code-driven one).
local function rerackOf(handle: Handle): StationAnimationConfig.Rerack?
	local rerackAnim: StationAnimationConfig.Rerack? = StationAnimationConfig.Reracks[handle.lift]
	if handle.muscle then
		-- (a muscle body's own re-rack, the same timing)
		local muscleRerack = handle.muscle.reracks[handle.lift]
		return if rerackAnim and muscleRerack and muscleRerack ~= ""
			then { id = muscleRerack, length = rerackAnim.length, barRackedAt = rerackAnim.barRackedAt }
			else nil
	end
	return rerackAnim
end

local function loadRerack(animator: Animator, lift: string, id: string): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.Name = "MeetRerack_" .. lift
	animation.AnimationId = id
	local ok, loaded = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	local track = loaded :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	return track
end

--[[
	Starts the re-rack all but weightless, stood still, as the lift begins, so everybody watching has downloaded it by the
	time it is needed (like the rep under the set-up). Without it the first re-rack a player ever sees in a weight class
	started about 0.6 s late: the lifter's arms dropped to their sides and the bar went down through their hips, then both
	came back up (74 and 93 kg squats, frame by frame in Studio, 2026-12-23).
]]
local function readyRerack(handle: Handle)
	local rerackAnim = if handle.lift == "Deadlift" then nil else rerackOf(handle)
	local animator = animatorOf(handle.character)
	if rerackAnim == nil or rerackAnim.id == "" or animator == nil or handle.rerackReady ~= nil then
		return
	end
	local track = loadRerack(animator, handle.lift, rerackAnim.id)
	if track then
		handle.rerackReady = track
		track:Play(0, 0.001, 0)
	end
end

--[[
	Sets `character` up for `lift` at `rack` and starts the lift's animation at
	its setup stage. Holds the character still (anchored). Returns the handle,
	or nil when the rack has no layout or the character no root.
]]
function MeetLiftAnimation.begin(character: Model, rack: Model, lift: string): Handle?
	local root = rootOf(character)
	local frame = root and frameFor(character, root, rack, lift)
	local stages = StationAnimationConfig.MeetStages[lift]
	if root == nil or frame == nil or stages == nil then
		return nil
	end
	-- (Put at the lift's spot further down: at once without a setup animation, or as its setup starts.)
	root.Anchored = true
	character:SetAttribute(LIFT_ATTRIBUTE, lift)
	local rackValue = character:FindFirstChild(RACK_VALUE)
	if rackValue == nil or not rackValue:IsA("ObjectValue") then
		local made = Instance.new("ObjectValue")
		made.Name = RACK_VALUE
		made.Parent = character
		rackValue = made
	end
	(rackValue :: ObjectValue).Value = rack

	local handle: Handle = { character = character, lift = lift, track = nil, failTrack = nil, token = 0, reached = 0 }
	local animator = animatorOf(character)
	local function load(id: string?, name: string): AnimationTrack?
		if animator == nil or id == nil or id == "" then
			return nil
		end
		local animation = Instance.new("Animation")
		animation.Name = name
		animation.AnimationId = id
		local ok, loaded = pcall(function()
			return (animator :: Animator):LoadAnimation(animation)
		end)
		if not ok then
			return nil
		end
		local track = loaded :: AnimationTrack
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		return track
	end
	-- (the sumo deadlift's own rep and set-ups, same stage times: StationAnimationConfig.Sumo)
	-- (A LIVE MUSCLE BODY lifts its own rep, solved for its weight class: MuscleLiftAnimations, 2026-12-09. The cartoon
	-- body's animations do not fit its skeleton. A sumo puller gets the body's own sumo rep and set-ups; while they are
	-- not uploaded for it, it pulls conventional.)
	local muscle = MuscleLiftAnimations.forCharacter(character)
	local muscleRep = muscle and muscle.reps[lift]
	if muscleRep == nil or muscleRep == "" then
		muscle, muscleRep = nil, nil
	end
	handle.muscle = muscle
	local muscleSumo = if muscle then muscle.reps.DeadliftSumo else nil
	local sumo = pullsSumo(character, lift) and (muscle == nil or (muscleSumo ~= nil and muscleSumo ~= ""))
	if sumo and muscleSumo then
		muscleRep = muscleSumo
	end
	handle.sumo = sumo
	handle.track = load(if muscleRep then muscleRep
		elseif sumo then StationAnimationConfig.Sumo.animationId
		else StationAnimationConfig.AnimationIds[lift], "MeetLift_" .. lift)
	local setupStage = stages.setup
	-- Into the rep animation's setup pose (held, or played for the deadlift's hinge without a setup animation).
	local function startRep(fade: number)
		local track = handle.track
		if track then
			track:Play(fade, 1, 0)
			stage(handle, setupStage[1], setupStage[2], setupStage[2] - setupStage[1])
		end
	end

	local sumoSetups = StationAnimationConfig.Sumo.setups
	local sumoPick = if sumo and #sumoSetups > 0 then math.random(1, #sumoSetups) else 0
	local setup = if sumoPick > 0 then sumoSetups[sumoPick] else setupOf(lift)
	if muscle then
		-- (its own set-up: the same length and bar moment as the cartoon one, made by the same script; none = no set-up)
		local muscleSetup = muscle.setups[if sumoPick == 1 then "DeadliftSumo"
			elseif sumoPick > 1 then "DeadliftSumo_B"
			else lift]
		setup = if setup and muscleSetup and muscleSetup ~= ""
			then { id = muscleSetup, length = setup.length, barHeldAt = setup.barHeldAt }
			else nil
	end
	local setupTrack = if setup then load(setup.id, "MeetSetup_" .. lift) else nil
	-- (an entrance that goes straight into the lift: MeetEntrance marks the lifter, this set-up uses the mark up)
	local quickName = character:GetAttribute("MeetQuickSetup")
	character:SetAttribute("MeetQuickSetup", nil)
	local quickSet = if typeof(quickName) == "string" then StationAnimationConfig.QuickSetups[quickName] else nil
	local quick = quickSet and quickSet[lift]
	if quickName and (setup == nil or setupTrack == nil or quick == nil) then
		character:SetAttribute("ActedMove", nil)
	end
	if setup == nil or setupTrack == nil then
		character:PivotTo(frame)
		startRep(FADE_SECONDS)
		readyRerack(handle)
		return handle
	end
	-- The set-up is over: the rep animation takes over on the same pose.
	local function handOver()
		if handle.track then
			handle.track:AdjustWeight(1, SETUP_HANDOVER_SECONDS)
		end
		setupTrack:Stop(SETUP_HANDOVER_SECONDS)
		handle.setupTrack = nil
		character:SetAttribute(BAR_HELD_ATTRIBUTE, nil)
		task.delay(SETUP_HANDOVER_SECONDS + 0.1, function()
			setupTrack:Destroy()
		end)
	end
	-- A QUICK SET-UP (StationAnimationConfig.QuickSetups): gone, there, gone, there. The body and the pose change while the
	-- lifter is out of sight; every screen counts the same times from ActedArrived.
	if quick then
		local gap = StationAnimationConfig.QuickGapSeconds
		local total, barAt = 0, nil :: number?
		for _, part in ipairs(quick) do
			total += gap
			if barAt == nil and setup.barHeldAt <= part.to then
				barAt = total + math.max(0, (setup.barHeldAt - part.from) / (part.to - part.from) * part.seconds)
			end
			total += part.seconds
		end
		local began = os.clock()
		handle.setupTrack = setupTrack
		handle.readyAt = began + total
		handle.barLeavesAt = began + (barAt or total)
		character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
		character:SetAttribute("ActedSteps", lift)
		character:SetAttribute("ActedArrived", Workspace:GetServerTimeNow())
		task.spawn(function()
			local function current(): boolean
				return handle.setupTrack == setupTrack and character.Parent ~= nil
			end
			-- (waits until this many seconds after the start, so that the waits' own small errors do not add up)
			local function waitTill(at: number): boolean
				task.wait(math.max(0, began + at - os.clock()))
				return current()
			end
			if barAt and setup.barHeldAt < setup.length - SETUP_HANDOVER_SECONDS then
				task.delay(barAt, function()
					if current() then
						character:SetAttribute(BAR_HELD_ATTRIBUTE, true)
					end
				end)
			end
			local at = 0
			for index, part in ipairs(quick) do
				if not waitTill(at + gap * 0.55) then
					return
				end
				if index == 1 then
					character:PivotTo(frame)
					setupTrack:Play(0, 1, 0)
					local rep = handle.track
					if rep then
						rep:Play(0, 0.001, 0)
						stage(handle, setupStage[2], setupStage[2], 0)
					end
					readyRerack(handle)
				end
				setupTrack:AdjustSpeed(0)
				setupTrack.TimePosition = part.from
				if not waitTill(at + gap) then
					return
				end
				setupTrack:AdjustSpeed((part.to - part.from) / part.seconds)
				at += gap + part.seconds
				if not waitTill(at - (if index == #quick then SETUP_HANDOVER_SECONDS else 0)) then
					return
				end
				if index < #quick then
					setupTrack:AdjustSpeed(0)
				end
			end
			handOver()
			task.wait(0.8)
			if character:GetAttribute("ActedSteps") == lift then
				character:SetAttribute("ActedMove", nil)
				character:SetAttribute("ActedSteps", nil)
			end
		end)
		return handle
	end
	-- From where they stand to where the setup starts first, when they are not there (a warm-up rack's spot).
	local approach = MeetLiftAnimation.approachFor(rack, lift)
	local walkSeconds = 0
	if approach then
		local here = character:GetPivot().Position
		local away = Vector3.new(here.X - approach.Position.X, 0, here.Z - approach.Position.Z)
		if away.Magnitude > PRE_WALK_STUDS then
			walkSeconds = ComputerLifters.walkSeconds(character, {}, approach)
		end
	end
	handle.setupTrack = setupTrack
	local stood = false -- (at the lift's spot, the set-up playing)
	handle.endSetup = function()
		if not stood then
			stood = true
			character:PivotTo(frame)
			if handle.track then
				handle.track:Play(0, 0.001, 0)
			end
			readyRerack(handle)
		end
		handOver()
	end
	handle.readyAt = os.clock() + walkSeconds + setup.length
	handle.barLeavesAt = os.clock() + walkSeconds + setup.barHeldAt
	-- The bar stays where it rests (the J-cups, the floor) until the setup takes it.
	character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
	task.spawn(function()
		local function current(): boolean
			return handle.setupTrack == setupTrack and character.Parent ~= nil
		end
		if walkSeconds > 0 and approach then
			ComputerLifters.walkBody(character, {}, approach, current)
		end
		if not current() then
			return
		end
		stood = true
		-- The root part goes to the lift's spot and the setup starts in the same step: its first pose stands the body
		-- where the walk ended. (No fade in: fading would slide the body between the two spots.)
		character:PivotTo(frame)
		setupTrack:Play(0)
		-- The rep animation starts now too, all but weightless, held where the setup ends (set at the bar), so every
		-- player's copy is already there at the hand-over. (Started at the hand-over, clients first showed its start,
		-- standing, for a moment: the deadlift stood up and bent down again.)
		local rep = handle.track
		if rep then
			rep:Play(0, 0.001, 0)
			stage(handle, setupStage[2], setupStage[2], 0)
		end
		readyRerack(handle)
		if setup.barHeldAt < setup.length - SETUP_HANDOVER_SECONDS then
			task.delay(setup.barHeldAt, function()
				if current() then
					character:SetAttribute(BAR_HELD_ATTRIBUTE, true)
				end
			end)
		end
		task.wait(math.max(0, setup.length - SETUP_HANDOVER_SECONDS))
		if not current() then
			return
		end
		handOver()
	end)
	return handle
end

--[[
	Where the walk to the rack ends for `lift` (a floor point facing the rack),
	walking straight in from the entrance: in front of the bar for squat, at
	the foot of the bench for bench, behind the floor bar for deadlift. Nil
	when the rack has no layout.
]]
function MeetLiftAnimation.approachFor(rack: Model, lift: string): CFrame?
	local layout = StationLayout.of(rack)
	if layout == nil then
		return nil
	end
	local _, deadliftStandZ = StationLayout.deadliftZ(rack, layout)
	local z = (if setupOf(lift) then SETUP_APPROACH_Z[lift] else APPROACH_Z[lift]) or deadliftStandZ
	return StationLayout.floorFrame(rack) * CFrame.new(0, 0, z) * FACING_RACK
end

--[[
	The part of the lift before the referee's start command (GAME_DESIGN §37.5),
	played now; returns how long it takes in seconds. Squat: unrack, then step
	slowly back from the rack with the bar on the back and settle into the
	stance. Bench: unrack and get steady. Deadlift: hinge down to the bar and
	set (the setup already did it).
]]
function MeetLiftAnimation.unrack(handle: Handle?): number
	if handle == nil then
		return 0
	end
	if handle.readyAt then
		-- The setup animation does it all; the command comes once it is over.
		return math.max(0, handle.readyAt - os.clock()) + SETUP_SETTLE_SECONDS
	end
	if handle.lift == "Bench" then
		return BENCH_STEADY_SECONDS
	elseif handle.lift ~= "Squat" then
		return SETTLE_SECONDS
	end
	local character = handle.character
	local root = rootOf(character)
	if root == nil then
		return 0
	end
	local token = handle.token
	local start = character:GetPivot()
	task.spawn(function()
		task.wait(UNRACK_HOLD_SECONDS)
		-- Step by step: each step moves back, eased, then a short stop, like a real walk-out.
		local stepSeconds = WALKOUT_SECONDS / WALKOUT_STEPS
		local stepLength = (SQUAT_UNDER_Z - WALKOUT_Z) / WALKOUT_STEPS
		for step = 1, WALKOUT_STEPS do
			local elapsed = 0
			local moveSeconds = stepSeconds * 0.7
			while elapsed < moveSeconds do
				if handle.token ~= token or not character.Parent then
					return
				end
				elapsed = math.min(moveSeconds, elapsed + task.wait())
				local u = elapsed / moveSeconds
				local eased = u * u * (3 - 2 * u)
				-- Backwards = along the lifter's own -LookVector (they face the rack).
				character:PivotTo(start * CFrame.new(0, 0, ((step - 1) + eased) * stepLength))
			end
			task.wait(stepSeconds * 0.3)
		end
	end)
	return UNRACK_HOLD_SECONDS + WALKOUT_SECONDS + SETTLE_SECONDS
end

--[[
	Waits for a set-up that runs behind (a busy server walks a lifter to the rack slower than planned: with 20 lifters the lift
	was started while the set-up still played, so they did the squat with the bar left in the rack, user 2026-12-30), `most`
	seconds at the longest; then it is ended. `gone` = the lifter is no longer lifting.
]]
function MeetLiftAnimation.settle(handle: Handle?, most: number, gone: () -> boolean)
	local till = os.clock() + most
	while handle and handle.setupTrack and os.clock() < till and not gone() do
		task.wait()
	end
end

-- Seconds until the bar comes out of the J-cups (its sound): later with a setup animation, now without one.
function MeetLiftAnimation.unrackSoundIn(handle: Handle?): number
	local at = handle and handle.barLeavesAt
	return if at then math.max(0, at - os.clock()) else 0
end

--[[
	Minigame phase `index` started and can run `seconds`. Moves through its
	stretch over that time, or, when `driven` (a player's first phase, GAME_DESIGN
	§37.5), waits at its start for MeetLiftAnimation.progress to move it.
]]
function MeetLiftAnimation.phase(handle: Handle?, index: number, seconds: number?, driven: boolean?)
	local stages = handle and StationAnimationConfig.MeetStages[handle.lift]
	local stretch = stages and stages.phases[index]
	if handle == nil or stretch == nil then
		return
	end
	handle.reached = 0
	-- (the set-up is over once the lift starts, however slow the server is: never a lift with the bar left in the rack)
	if handle.setupTrack and handle.endSetup then
		handle.endSetup()
	end
	if driven then
		stage(handle, stretch[1], stretch[1], 0)
	else
		stage(handle, stretch[1], stretch[2], math.max(0.3, seconds or 1))
	end
end

--[[
	The running minigame (phase `index`) is `fraction` (0..1) of the way through
	(MeetLiftProgress): the lift moves to that point of the phase's stretch, never
	back (user 2026-11-02: "If my progress bar goes down just make my character
	stand still"). Short glides between the updates keep it smooth.
]]
function MeetLiftAnimation.progress(handle: Handle?, index: number, fraction: number)
	local stages = handle and StationAnimationConfig.MeetStages[handle.lift]
	local stretch = stages and stages.phases[index]
	local track = handle and handle.track
	if handle == nil or stretch == nil or track == nil or fraction <= handle.reached then
		return
	end
	handle.reached = math.min(1, fraction)
	local target = stretch[1] + (stretch[2] - stretch[1]) * handle.reached
	stage(handle, track.TimePosition, target, PROGRESS_GLIDE_SECONDS)
end

--[[
	The lift is over. After a good lift: the finish (stand up, press, lower).
	After a miss: `fail` (GAME_DESIGN §37.5 "The fail animations"; the caller
	picks it, so a player's own unlocked fail can replace the default). Its
	animation cross-fades in from where the lift stopped; without a published
	animation the lifter holds there. Either way the bar stays in the hands
	until the fail's release, then goes back to its rest (the spotters take it).
	Returns how long the finish or the fail lasts, in seconds.
]]
-- Whether `handle`'s lift is a sumo deadlift (StationAnimationConfig.Sumo).
function MeetLiftAnimation.isSumo(handle: Handle?): boolean
	return handle ~= nil and handle.sumo == true
end

-- `fail` for `handle`'s lift: a sumo lifter gets the sumo version of the same fail (it is itself when already sumo).
function MeetLiftAnimation.failFor(handle: Handle?, fail: StationAnimationConfig.Fail?): StationAnimationConfig.Fail?
	local set = fail and fail.set -- (a gear set's own fail stays that set's, whichever body plays it)
	local crush = StationAnimationConfig.crushOf(fail)
	if crush and not crush.plays then
		-- (no animation: they hold where the lift stopped until it lands on them)
		return { id = "", length = crush.length, release = crush.release, catch = nil, set = set }
	end
	if fail and handle and handle.sumo then
		fail = StationAnimationConfig.sumoFailFor(fail)
	end
	if fail and crush then
		fail = { id = fail.id, length = crush.length, release = fail.release, catch = fail.catch, set = set, part = (fail :: any).part } :: any
	end
	-- (a muscle body's own version of it: the same length, release and catch, solved for its skeleton)
	if fail and handle and handle.muscle then
		local own = MuscleLiftAnimations.failFor(handle.character, StationAnimationConfig.failKey(fail))
		if own then
			return { id = own, length = fail.length, release = fail.release, catch = fail.catch, set = set }
		end
	end
	if fail and fail.set ~= set then
		return { id = fail.id, length = fail.length, release = fail.release, catch = fail.catch, set = set }
	end
	return fail
end

function MeetLiftAnimation.finish(handle: Handle?, good: boolean, fail: StationAnimationConfig.Fail?): number
	local stages = handle and StationAnimationConfig.MeetStages[handle.lift]
	if handle == nil or stages == nil then
		return 0
	end
	if not good then
		handle.token += 1
		local token = handle.token
		local character = handle.character
		local track = handle.track
		-- (a sumo lifter's miss: the sumo version of the same fail; StationAnimationConfig.sumoFailFor)
		fail = MeetLiftAnimation.failFor(handle, fail)
		if track then
			track:AdjustSpeed(0)
		end
		if fail == nil then
			return 0
		end
		local acted = fail.set and StationAnimationConfig.SetFails[fail.set]
		if acted then
			-- (every player's game acts the set's scene over the miss: client Meet/CelebrationFx, Meet/FerryFail)
			character:SetAttribute("ActedFail", string.format("%s,%.2f,%.2f,%s", handle.lift, fail.release, fail.length,
				string.match(fail.id, "%d+") or ""))
			character:SetAttribute("ActedMove", acted.acted)
			CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(fail.set :: string, Workspace:GetServerTimeNow(), character)
			-- (a little longer than the fail: on a slow computer its animation, which the scene follows, runs behind)
			task.delay(fail.length + 0.7, function()
				if character:GetAttribute("ActedMove") == acted.acted then
					character:SetAttribute("ActedMove", nil)
				end
			end)
		end
		character:SetAttribute(BAR_HELD_ATTRIBUTE, true)
		task.delay(fail.release, function()
			if handle.token == token and character.Parent then
				character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
			end
		end)
		local animator = animatorOf(character)
		if animator and fail.id ~= "" then
			local animation = Instance.new("Animation")
			animation.Name = "MeetFail_" .. handle.lift
			animation.AnimationId = fail.id
			local ok, loaded = pcall(function()
				return (animator :: Animator):LoadAnimation(animation)
			end)
			if ok then
				local failTrack = loaded :: AnimationTrack
				failTrack.Priority = Enum.AnimationPriority.Action
				failTrack.Looped = false
				failTrack:Play(FAIL_FADE_SECONDS)
				handle.failTrack = failTrack
				-- Holds its last frame (standing again) until the walk back stops it.
				failTrack.Stopped:Once(function()
					if handle.failTrack == failTrack then
						failTrack:Play(0, 1, 0)
						failTrack.TimePosition = math.max(0, fail.length - 0.05)
					end
				end)
				holdThenStop(track, FAIL_FADE_SECONDS)
			end
		end
		return fail.length
	end
	local finish = stages.finish
	stage(handle, finish[1], finish[2], finish[2] - finish[1])
	return finish[2] - finish[1]
end

--[[
	After a MISSED bench the spotters have the bar and he is still lying on the bench: he sits up and stands up, the second
	half of his own re-rack (Reracks.Bench, from just after his hands leave the racked bar), and ends standing at the
	set-up's start, like after a good lift. Before, the walk off started from the lying pose: stood up with his facing
	pointing at the ceiling, he sank into the floor and popped up mid-walk (Studio 2026-11-15). Returns the seconds it
	takes (0: nothing to do, a squat or deadlift miss ends on his feet).
]]
function MeetLiftAnimation.getUp(handle: Handle?): number
	if handle == nil or handle.lift ~= "Bench" then
		return 0
	end
	local character = handle.character
	local rerackAnim = StationAnimationConfig.Reracks.Bench
	local root = rootOf(character)
	local animator = animatorOf(character)
	local rackValue = character:FindFirstChild(RACK_VALUE)
	local rack = if rackValue and rackValue:IsA("ObjectValue") then rackValue.Value else nil
	local approach = if rack and rack:IsA("Model") then MeetLiftAnimation.approachFor(rack, "Bench") else nil
	-- (a muscle body gets up with its own re-rack, the same timing; without one he walks off as before)
	local getUpId = if handle.muscle then handle.muscle.reracks.Bench else rerackAnim and rerackAnim.id
	if rerackAnim == nil or getUpId == nil or getUpId == "" or root == nil or animator == nil or approach == nil then
		return 0
	end
	local animation = Instance.new("Animation")
	animation.Name = "MeetGetUp_Bench"
	animation.AnimationId = getUpId
	local ok, loaded = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return 0
	end
	local track = loaded :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	handle.token += 1
	local token = handle.token
	handle.rerackTrack = track
	character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
	local from = math.min(rerackAnim.length, rerackAnim.barRackedAt + GET_UP_AFTER_RACKED_SECONDS)
	track:Play(GET_UP_FADE_SECONDS)
	track.TimePosition = from
	holdThenStop(handle.failTrack, GET_UP_FADE_SECONDS)
	local seconds = rerackAnim.length - from
	local standAt = (approach :: CFrame) + Vector3.new(0, standingHeight(character, root :: BasePart), 0)
	task.delay(math.max(0, seconds - 0.03), function()
		if handle.token ~= token or not character.Parent then
			return
		end
		character:PivotTo(standAt)
		track:Stop(0)
		if handle.rerackTrack == track then
			handle.rerackTrack = nil
		end
	end)
	return seconds
end

--[[
	After a good squat or bench the bar goes back in the rack with the lifter clear
	of it, so it never passes through them (user 2026-11-07).
	  Squat  they walk it back in, let it down into the J-cups, dip under it and step out.
	  Bench  it glides up into the J-cups while they stay lying under it.
	  Deadlift  nothing: it is already on the floor in front of them.
	Returns the seconds until the bar is in the rack, and until the lifter can go.
]]
-- `quick`: a set entrance's own way (StationAnimationConfig.QuickReracks): `name`, and `to`, the floor spot it ends on; `begin`
-- starts the scene that covers it.
function MeetLiftAnimation.rerack(handle: Handle?, quick: { name: string, to: CFrame, begin: (string) -> () }?): (number, number)
	if handle == nil or handle.lift == "Deadlift" then
		return 0, 0
	end
	local character = handle.character
	-- The lifter racks it HIMSELF (user 2026-11-15): his set-up backwards (StationAnimationConfig.Reracks), the bar in
	-- his hands / on his back until it sits in the rack, then he steps back to where the set-up started.
	local rerackAnim = rerackOf(handle)
	local root = rootOf(character)
	local animator = animatorOf(character)
	local rackValue = character:FindFirstChild(RACK_VALUE)
	local rack = if rackValue and rackValue:IsA("ObjectValue") then rackValue.Value else nil
	local approach = if rack and rack:IsA("Model") then MeetLiftAnimation.approachFor(rack, handle.lift) else nil
	if rerackAnim and rerackAnim.id ~= "" and root and animator and approach then
		local ready = handle.rerackReady
		handle.rerackReady = nil
		local track = ready or loadRerack(animator :: Animator, handle.lift, rerackAnim.id)
		if track then
			handle.token += 1
			local token = handle.token
			handle.rerackTrack = track
			character:SetAttribute(BAR_HELD_ATTRIBUTE, true)
			-- Over the lift's finishing pose (the same pose the re-rack starts on).
			if ready then
				ready.TimePosition = 0
				ready:AdjustSpeed(1)
				ready:AdjustWeight(1, FADE_SECONDS)
			else
				track:Play(FADE_SECONDS)
			end
			holdThenStop(handle.track, FADE_SECONDS)
			local ways = if quick then StationAnimationConfig.QuickReracks[quick.name] else nil
			local way = ways and ways[handle.lift]
			if quick and way then
				-- (the server moves things late in each gap: by then they are out of sight on every screen)
				local moveAt = StationAnimationConfig.QuickGapSeconds * 0.7
				local first, final = way.steps[1].off + moveAt, way.steps[#way.steps].off + moveAt
				local racked = rerackAnim.barRackedAt
				quick.begin(handle.lift)
				if way.jumpTo then
					racked = first + racked - way.jumpTo
					task.delay(first, function()
						if handle.token == token and character.Parent then
							track.TimePosition = way.jumpTo :: number
						end
					end)
				end
				task.delay(racked, function()
					if handle.token == token and character.Parent then
						character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
					end
				end)
				task.delay(final, function()
					if handle.token ~= token or not character.Parent then
						return
					end
					character:PivotTo(quick.to + Vector3.new(0, standingHeight(character, root :: BasePart), 0))
					track:Stop(0)
					if handle.rerackTrack == track then
						handle.rerackTrack = nil
					end
				end)
				return racked, way.steps[#way.steps].off + StationAnimationConfig.QuickGapSeconds + 0.45
			end
			task.delay(rerackAnim.barRackedAt, function()
				if handle.token == token and character.Parent then
					character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
				end
			end)
			-- Its last pose stands him at the set-up's start (the approach spot): put the body there as it ends, so the
			-- walk back starts where he is seen (no snap back under the bar).
			local standAt = (approach :: CFrame) + Vector3.new(0, standingHeight(character, root :: BasePart), 0)
			task.delay(math.max(0, rerackAnim.length - 0.03), function()
				if handle.token ~= token or not character.Parent then
					return
				end
				character:PivotTo(standAt)
				track:Stop(0)
				if handle.rerackTrack == track then
					handle.rerackTrack = nil
				end
			end)
			return rerackAnim.barRackedAt, rerackAnim.length
		end
	end
	if handle.lift == "Bench" then
		character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
		return 0, RERACK_BENCH_SECONDS
	end
	local stages = StationAnimationConfig.MeetStages.Squat
	local dip = stages.phases[1]
	handle.token += 1
	local token = handle.token
	-- Moves the character `distance` backwards (its own +Z) over `seconds`, eased.
	local function move(distance: number, seconds: number)
		local start = character:GetPivot()
		local elapsed = 0
		while elapsed < seconds do
			if handle.token ~= token or not character.Parent then
				return
			end
			elapsed = math.min(seconds, elapsed + task.wait())
			local u = elapsed / seconds
			character:PivotTo(start * CFrame.new(0, 0, distance * (u * u * (3 - 2 * u))))
		end
	end
	character:SetAttribute(BAR_HELD_ATTRIBUTE, true)
	task.spawn(function()
		move(WALKOUT_Z - SQUAT_UNDER_Z, RERACK_WALK_SECONDS)
		if handle.token ~= token or not character.Parent then
			return
		end
		character:SetAttribute(BAR_HELD_ATTRIBUTE, false)
		-- Down under the bar (part of the way into the squat), then back out from under it.
		stage(handle, dip[1], dip[1] + (dip[2] - dip[1]) * RERACK_DIP_SHARE, RERACK_DIP_SECONDS)
		token = handle.token
		task.wait(RERACK_DIP_SECONDS)
		move(RERACK_STEP_OUT_STUDS, RERACK_STEP_OUT_SECONDS)
	end)
	return RERACK_WALK_SECONDS, RERACK_WALK_SECONDS + RERACK_DIP_SECONDS + RERACK_STEP_OUT_SECONDS
end

-- Ends the lift: stops the animation and takes the marks off. Leaves the character where it is (still anchored).
function MeetLiftAnimation.stop(handle: Handle?)
	if handle == nil then
		return
	end
	handle.token += 1
	local track, failTrack, setupTrack = handle.track, handle.failTrack, handle.setupTrack
	handle.track, handle.failTrack, handle.setupTrack = nil, nil, nil
	local rerackTrack = handle.rerackTrack
	handle.rerackTrack = nil
	if rerackTrack then
		rerackTrack:Stop(FADE_SECONDS)
		rerackTrack:Destroy()
	end
	local rerackReady = handle.rerackReady
	handle.rerackReady = nil
	if rerackReady then
		rerackReady:Stop(0)
		rerackReady:Destroy()
	end
	if setupTrack then
		setupTrack:Stop(FADE_SECONDS)
		setupTrack:Destroy()
	end
	if track then
		track:Stop(FADE_SECONDS)
		track:Destroy()
	end
	if failTrack then
		failTrack:Stop(FADE_SECONDS)
		failTrack:Destroy()
	end
	local character = handle.character
	if character.Parent then
		character:SetAttribute(LIFT_ATTRIBUTE, nil)
		character:SetAttribute(BAR_HELD_ATTRIBUTE, nil)
		local rackValue = character:FindFirstChild(RACK_VALUE)
		if rackValue then
			rackValue:Destroy()
		end
	end
end

return MeetLiftAnimation
