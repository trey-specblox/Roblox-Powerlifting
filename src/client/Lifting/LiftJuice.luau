--!strict
--[[
	LiftJuice
	Client / Lifting

	How a meet lift FEELS on the lifter's own screen (user 2026-12-20: "meets are very anti climatic, like there is no
	signs of struggle", "the act of doing the squat and bench and deadlift have no feeling to it"). Plan approved
	2026-12-20 from the study of 13 Roblox videos (References/Game Feel Study, effects 1-4); every number is in
	LiftJuiceConfig.

		1  THE GRIND       the minigames say how the lift is going (progress / control); while it is going badly the
		                   screen's edges close in dark red and pulse like a heartbeat, the camera trembles a little, the
		                   bar rattles and the crowd yells harder ("UP! UP!"); recovering eases it off (Steal an Egg's
		                   danger edges, Gym League's draining bar, the battle games' strain before the burst)
		2  GRADES          a word for every timing press in the ring's own middle (PERFECT / GOOD / EARLY / LATE: Fisch's grade words), a spark per mash
		                   press and typed letter, a red shake on a wrong letter, LOCKED IN while the squat marker holds
		3  LOCKOUT HIT     a made lift: a short soft flash, a small camera kick, chalk off the hands (LiftWorldFx); a no
		                   lift: the colour drains for a moment and the red edges flash
		4  VERDICT LADDER  the GOOD LIFT / NO LIFT banner pops in; what the lift did (the meet's "moment": NEW BEST!,
		                   NEW GYM RECORD!...) takes over the meet card's own banner when it shows: it pops in, gold for a
		                   best, purple for a record, more "!" the bigger, the kg gained, sparks and photographers' flashes

	Real meets are LOUD during a lift (memory: real-meet-atmosphere): nothing here quietens the hall. Screen effects are
	this player's own only (no-screen-clutter); the world bursts everyone near sees are LiftWorldFx's.

	THE CAMERA: the tremble and the kick are added at RenderPriority.Last + 1 and taken off again before
	RenderPriority.First, so no camera script (MeetLiftMoment, CinemaSmoother) ever reads them (the camera session's rule,
	2026-12-20).

	Display only: it decides nothing and saves nothing. The server still judges every press and every lift.
	PERFORMANCE: one ScreenGui made once (4 edge strips, a flash, a small pool of sparks and dots), one
	ColorCorrectionEffect, two render-step binds that do nothing while idle.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LiftJuiceConfig"))
local MeetFolder = script.Parent.Parent:WaitForChild("Meet")
local MeetSoundController = require(MeetFolder:WaitForChild("MeetSoundController"))
local LiftWorldFx = require(MeetFolder:WaitForChild("LiftWorldFx"))
local CelebrationCheer = require(MeetFolder:WaitForChild("CelebrationCheer"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local LiftJuice = {}

local GRIND = Config.Grind
local GRADES = Config.Grades
local HIT = Config.Hit
local LADDER = Config.Ladder

local APPLY_STEP = "LiftJuiceCameraApply"
local UNDO_STEP = "LiftJuiceCameraUndo"
local SPARK_POOL = 18
local DOT_POOL = 16
-- Where sparks start when they have no panel piece to come off (share of the screen's height).
local WORD_Y = 0.24

-- The crowd's extra shouts in the grind (MeetSoundConfig cues), and the lift's own words.
local GRIND_SHOUTS = { "LiftShout1", "LiftShout2", "LiftShout6", "LiftShout7", "LiftShout13", "LiftShout14", "LiftShout15",
	"LiftShout17", "LiftShout18", "LiftShout19", "LiftShout20", "LiftShout21" }
local LIFT_SHOUTS: { [string]: { string } } = {
	Squat = { "SquatShout1", "SquatShout2", "SquatShout3" },
	Bench = { "BenchShout1", "BenchShout2", "BenchShout3" },
	Deadlift = { "DeadliftShout1", "DeadliftShout2", "DeadliftShout3" },
}

type Screen = {
	gui: ScreenGui,
	edges: { Frame },
	-- (phones only) a soft slanted strip over each corner, so the red closes in round rather than as a box
	corners: { Frame },
	flash: Frame,
	sparks: { Frame },
	dots: { Frame },
}

local screen: Screen? = nil
local colour: ColorCorrectionEffect? = nil
local sounds: { [string]: Sound } = {}
local started = false

-- The grind's state.
local inPhase = false
local liftName: string? = nil
local floorTrouble = 0
local targetTrouble = 0
local trouble = 0
local beatPhase = 0
local sampleFraction: number? = nil
local sampleClock = 0
local lastShoutAt = 0
local lastRattleAt = 0
-- The squat marker: on the bar since, and whether this hold said LOCKED IN yet.
local onBarSince: number? = nil
local lockedInSaid = false
local offBarSaidAt = 0
-- The camera: what was added this frame (taken off again before the next).
local applied: CFrame? = nil
local appliedFov = 0
local kickStarted = -math.huge
local tremble = CFrame.identity
local trembleNextAt = 0
local lastSparkAt = 0
local nextSpark = 1
local nextDot = 1
local ladderToken = 0
-- How close the lift is to failing (0..1), from the minigame's own clock and meter (LiftJuice.closeness).
local targetDanger = 0
local danger = 0
-- The red edges as drawn now (0..1.4).
local edgesShown = 0
-- The blur: fear near failure, and the hit of a failed lift that hurts (LiftJuice.hurt).
local blur: BlurEffect? = nil
local hurtStarted = -math.huge
local hurtStrength = 0
-- When this player's last lift was missed (a bar caught just after it is theirs).
local lastMissAt = -math.huge

local function atMeet(): boolean
	if not Config.OnlyAtMeets then
		return true
	end
	local character = Players.LocalPlayer.Character
	return character ~= nil and character:GetAttribute("MeetLift") ~= nil
end

local function play(name: string)
	local sound = sounds[name]
	if sound then
		sound.TimePosition = 0
		sound:Play()
	end
end

local function lifterAt(): Vector3?
	local character = Players.LocalPlayer.Character
	return if character then character:GetPivot().Position else nil
end

-- A strip at one edge of the screen that fades from dark at the edge to clear inwards.
local function edgeStrip(gui: ScreenGui, side: string): Frame
	local strip = Instance.new("Frame")
	strip.Name = "Edge" .. side
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = GRIND.EdgeColour
	strip.BackgroundTransparency = 1
	strip.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.6),
		NumberSequenceKeypoint.new(1, 1) })
	-- The gradient runs from the screen's edge (0) inwards (1).
	gradient.Rotation = if side == "Top" then 90 elseif side == "Bottom" then -90 elseif side == "Left" then 0 else 180
	gradient.Parent = strip
	return strip
end

-- A strip lying across one corner of the screen, dark at the corner and clear inwards.
local CORNERS = {
	{ at = Vector2.new(0, 0), turn = 45 }, { at = Vector2.new(1, 0), turn = 135 },
	{ at = Vector2.new(1, 1), turn = 225 }, { at = Vector2.new(0, 1), turn = 315 },
}
local function cornerStrip(gui: ScreenGui, index: number): Frame
	local strip = Instance.new("Frame")
	strip.Name = "Corner" .. index
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.fromScale(CORNERS[index].at.X, CORNERS[index].at.Y)
	strip.Rotation = CORNERS[index].turn
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = GRIND.EdgeColour
	strip.BackgroundTransparency = 1
	strip.Parent = gui
	local gradient = Instance.new("UIGradient")
	-- (its middle is the corner itself: the outer half is off the screen)
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.75, 0.6), NumberSequenceKeypoint.new(1, 1) })
	gradient.Parent = strip
	return strip
end

local function build(): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = "LiftJuice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- Under the minigame panels and the banner, so the effects never cover what the player must read.
	gui.DisplayOrder = -1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- The edges and the flash reach the glass: a phone keeps a normal gui clear of its notch and rounded corners, so the
	-- red stopped short of the screen's sides, like a box (user's phone, 2026-12-21).
	local whole = Instance.new("ScreenGui")
	whole.Name = "LiftJuiceEdges"
	whole.ResetOnSpawn = false
	whole.ScreenInsets = Enum.ScreenInsets.None
	whole.DisplayOrder = -2
	whole.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	whole.Parent = gui.Parent

	local edges = { edgeStrip(whole, "Top"), edgeStrip(whole, "Bottom"), edgeStrip(whole, "Left"), edgeStrip(whole, "Right") }
	local corners: { Frame } = {}
	if UIStyle.isTouchOnly() then
		for index = 1, #CORNERS do
			corners[index] = cornerStrip(whole, index)
		end
	end

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 5
	flash.Parent = whole

	-- The sparks fly over everything (above the panels they come off); the edges, the flash and the photographers'
	-- flashes stay under them.
	local top = Instance.new("ScreenGui")
	top.Name = "LiftJuiceTop"
	top.ResetOnSpawn = false
	top.IgnoreGuiInset = true
	top.DisplayOrder = 2
	top.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	top.Parent = gui.Parent

	local function poolOf(count: number, name: string, size: number, round: boolean): { Frame }
		local list: { Frame } = {}
		for index = 1, count do
			local frame = Instance.new("Frame")
			frame.Name = name .. index
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Size = UDim2.fromOffset(size, size)
			frame.BorderSizePixel = 0
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			frame.BackgroundTransparency = 1
			frame.Rotation = 45
			frame.ZIndex = 8
			-- (round = a photographer's flash, under the panels; the sparks fly over them)
			frame.Parent = if round then gui else top
			if round then
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = frame
			end
			table.insert(list, frame)
		end
		return list
	end

	return {
		gui = gui, edges = edges, corners = corners, flash = flash,
		sparks = poolOf(SPARK_POOL, "Spark", 10, false), dots = poolOf(DOT_POOL, "PhotoFlash", 14, true),
	}
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal):Play()
end

-- The edges for a darkness 0..1 (and how far in they reach).
local function setEdges(current: Screen, amount: number)
	local reach = GRIND.EdgeReach * math.clamp(amount, 0, 1.4)
	local transparency = 1 - GRIND.EdgeStrength * math.clamp(amount, 0, 1)
	local top, bottom, left, right = current.edges[1], current.edges[2], current.edges[3], current.edges[4]
	top.Size = UDim2.fromScale(1, reach)
	top.Position = UDim2.fromScale(0, 0)
	bottom.Size = UDim2.fromScale(1, reach)
	bottom.Position = UDim2.fromScale(0, 1 - reach)
	left.Size = UDim2.fromScale(reach * 0.75, 1)
	left.Position = UDim2.fromScale(0, 0)
	right.Size = UDim2.fromScale(reach * 0.75, 1)
	right.Position = UDim2.fromScale(1 - reach * 0.75, 0)
	for _, strip in current.edges do
		strip.BackgroundTransparency = transparency
	end
	local whole = current.flash.AbsoluteSize
	local deep = whole.Y * GRIND.CornerReach * math.clamp(amount, 0, 1.4)
	for _, strip in current.corners do
		strip.Size = UDim2.fromOffset(deep * 2, whole.Y * 2)
		strip.BackgroundTransparency = transparency
	end
end

-- The middle of a gui object on the screen (pixels, from the very top: this module's guis ignore the top bar's inset),
-- or a spot above the middle.
local function centreOf(anchor: GuiObject?): Vector2
	local current = screen
	if anchor and anchor.Parent then
		local middle = anchor.AbsolutePosition + anchor.AbsoluteSize / 2
		local holder = anchor:FindFirstAncestorOfClass("ScreenGui")
		if holder and not holder.IgnoreGuiInset then
			middle += GuiService:GetGuiInset()
		end
		return middle
	end
	local size = if current then current.gui.AbsoluteSize else Vector2.new(1280, 720)
	return Vector2.new(size.X / 2, size.Y * WORD_Y)
end

-- A few sparks flying out of a point (pixels), white or in a colour.
local function sparks(at: Vector2, count: number, tint: Color3, reach: number)
	local current = screen
	if current == nil then
		return
	end
	for _ = 1, count do
		local spark = current.sparks[nextSpark]
		nextSpark = nextSpark % #current.sparks + 1
		local angle = math.random() * math.pi * 2
		local distance = reach * (0.6 + math.random() * 0.6)
		spark.BackgroundColor3 = tint
		spark.BackgroundTransparency = 0
		spark.Size = UDim2.fromOffset(15, 15)
		spark.Position = UDim2.fromOffset(at.X, at.Y)
		tween(spark, 0.32, { Position = UDim2.fromOffset(at.X + math.cos(angle) * distance, at.Y + math.sin(angle) * distance),
			BackgroundTransparency = 1, Size = UDim2.fromOffset(4, 4) })
	end
end

local function flashScreen(strength: number, seconds: number, tint: Color3?)
	local current = screen
	if current == nil then
		return
	end
	current.flash.BackgroundColor3 = tint or Color3.new(1, 1, 1)
	current.flash.BackgroundTransparency = 1 - strength
	tween(current.flash, seconds, { BackgroundTransparency = 1 })
end

------------------------------------------------------------------------------------------------------------------------
-- 1. THE GRIND

-- A minigame phase starts. `phase` is its phase name ("SquatControl"), `intensityPercent` the attempt's % of max.
function LiftJuice.beginPhase(phase: any, intensityPercent: any)
	if not atMeet() then
		inPhase = false
		return
	end
	inPhase = true
	liftName = if typeof(phase) == "string" then string.match(phase, "^%u%l+") else nil
	local intensity = if typeof(intensityPercent) == "number" then intensityPercent else 0
	floorTrouble = GRIND.HeavyFloor * math.clamp((intensity - 85) / 15, 0, 1)
	targetTrouble = floorTrouble
	sampleFraction = nil
	onBarSince = nil
	lockedInSaid = false
end

--[[
	How close the running minigame is to failing, every redraw: `fraction` of the way to passing (0..1), `timeShare` of
	its time used (0..1), and whether it is losing ground right now. Near the end of the clock with lots still to do, or
	the squat's meter draining toward empty, is danger: the danger drone swells and speeds up, the heartbeat races and the
	view starts to blur at the edge of failure (user 2026-12-20: "a noise that lifters would want to escape that
	drastically increases momentum or fear the closer the lifter gets to failure").
]]
function LiftJuice.closeness(fraction: number, timeShare: number, slipping: boolean)
	if not inPhase then
		return
	end
	local DANGER = Config.Danger
	local left = 1 - math.clamp(fraction, 0, 1)
	local clock = math.clamp(timeShare, 0, 1)
	local value = left * (DANGER.Base + DANGER.ClockWeight * clock ^ 1.5)
	if not slipping then
		value *= DANGER.HoldingShare
	end
	targetDanger = math.clamp(value, 0, 1)
end

-- The phase is over (its verdict is in): the grind eases off.
function LiftJuice.endPhase()
	inPhase = false
	targetTrouble = 0
	targetDanger = 0
	sampleFraction = nil
	onBarSince = nil
end

--[[
	How far the running minigame has got (0..1), every redraw. The power ring and the typing bar losing ground, or
	gaining too slowly, is trouble. (The squat's control phase says it straight out: LiftJuice.control.)
]]
function LiftJuice.progress(fraction: number)
	if not inPhase then
		return
	end
	local now = os.clock()
	local last = sampleFraction
	if last == nil then
		sampleFraction, sampleClock = fraction, now
		return
	end
	local seconds = now - sampleClock
	if seconds < 0.2 then
		return
	end
	local rate = (fraction - last) / seconds
	sampleFraction, sampleClock = fraction, now
	local wanted = 0
	if rate < 0 then
		wanted = math.clamp(-rate / GRIND.SlipForFull, 0.5, 1)
	elseif rate < GRIND.SlowGain and fraction < 0.98 then
		wanted = GRIND.SlowTrouble
	end
	targetTrouble = math.max(wanted, floorTrouble)
end

-- The squat's control phase, every redraw: whether the marker is on the bar, and how full the meter is.
function LiftJuice.control(inside: boolean, fraction: number, anchor: GuiObject?)
	if not inPhase then
		return
	end
	local now = os.clock()
	if inside then
		targetTrouble = math.max(floorTrouble, if fraction < 0.98 then 0.12 else 0)
		if onBarSince == nil then
			onBarSince = now
		elseif not lockedInSaid and now - onBarSince >= GRADES.LockedInSeconds then
			-- Locked in: a tick and a spark off the marker (its panel already says MARKER ON THE BAR in white).
			lockedInSaid = true
			play("Good")
			sparks(centreOf(anchor), 6, Color3.new(1, 1, 1), 60)
		end
	else
		targetTrouble = GRIND.OffBarTrouble
		if onBarSince ~= nil and now - onBarSince > 0.5 and now - offBarSaidAt > 1.5 then
			offBarSaidAt = now
			play("Miss")
		end
		onBarSince = nil
		lockedInSaid = false
	end
end

------------------------------------------------------------------------------------------------------------------------
-- 2. GRADES

--[[
	A timing press, graded by where the ring was: the same angle the server judges, so the word always agrees with the
	verdict that follows. `angle` is the needle's, the zone runs from `zoneStart` for `zoneArc` degrees. Returns the
	word and its colour for the ring's own middle word (SkillCheckUI shows it there, so nothing new covers the panel),
	or nil away from a meet.
]]
function LiftJuice.timingPress(angle: number, zoneStart: number, zoneArc: number, anchor: GuiObject?): (string?, Color3?)
	if not atMeet() then
		return nil, nil
	end
	local centre = zoneStart + zoneArc / 2
	local kind
	if angle < zoneStart then
		kind = "Early"
	elseif angle > zoneStart + zoneArc then
		kind = "Late"
	elseif math.abs(angle - centre) <= zoneArc / 2 * GRADES.PerfectShare then
		kind = "Perfect"
	else
		kind = "Good"
	end
	local style = (GRADES.Words :: any)[kind]
	local at = centreOf(anchor)
	if kind == "Perfect" then
		play("Perfect")
		flashScreen(GRADES.PerfectFlash, 0.25, GRADES.Words.Perfect.colour)
		sparks(at, 10, GRADES.Words.Perfect.colour, 120)
	elseif kind == "Good" then
		play("Good")
		sparks(at, 5, Color3.new(1, 1, 1), 80)
	else
		play("Miss")
	end
	return style.text, style.colour
end

-- The timing ring ran out with no press.
function LiftJuice.timingMissed()
	if atMeet() then
		play("Miss")
	end
end

-- One mash press on the power ring: a spark off it (spaced out a little for a very fast masher).
function LiftJuice.mash(anchor: GuiObject?)
	if not inPhase then
		return
	end
	local now = os.clock()
	if now - lastSparkAt < GRADES.SparkGapSeconds then
		return
	end
	lastSparkAt = now
	local at = centreOf(anchor)
	local radius = if anchor then anchor.AbsoluteSize.X * 0.45 else 60
	local angle = math.random() * math.pi * 2
	sparks(at + Vector2.new(math.cos(angle), math.sin(angle)) * radius, 3, Color3.new(1, 1, 1), 60)
end

-- One typed letter on the deadlift: a right one sparks off its box, a wrong one shakes it red.
function LiftJuice.typed(hit: boolean, anchor: GuiObject?)
	if not inPhase then
		return
	end
	if hit then
		play("Typed")
		sparks(centreOf(anchor), 4, Color3.new(1, 1, 1), 60)
	else
		play("Miss")
		if anchor then
			anchor.Rotation = 6
			tween(anchor, 0.35, { Rotation = 0 }, Enum.EasingStyle.Elastic)
		end
		local current = screen
		if current then
			-- A short red pulse of the edges.
			trouble = math.max(trouble, 0.7)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- 3. LOCKOUT HIT and 4. THE VERDICT

-- The attempt's verdict is in. `banner` is the GOOD LIFT / NO LIFT slab, to pop in.
function LiftJuice.verdict(passed: boolean, banner: GuiObject?)
	if not atMeet() then
		return
	end
	inPhase = false
	targetTrouble = 0
	targetDanger = 0
	if banner then
		local scale = banner:FindFirstChild("LiftJuicePop") :: UIScale?
		if scale == nil then
			local made = Instance.new("UIScale")
			made.Name = "LiftJuicePop"
			made.Parent = banner
			scale = made
		end
		local pop = scale :: UIScale
		pop.Scale = LADDER.PopFrom
		tween(pop, LADDER.PopSeconds, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	if passed then
		-- Relief: the danger cuts off at once, the lockout lands, and the reward sting follows it.
		trouble, danger = 0, 0
		flashScreen(HIT.Flash, HIT.FlashSeconds)
		kickStarted = os.clock()
		play("Lockout")
		task.delay(HIT.SuccessDelay, play, "Success")
		-- The crowd stays up until the celebration.
		CelebrationCheer.lifted()
		local character = Players.LocalPlayer.Character
		if character then
			LiftWorldFx.chalkHands(character)
		end
	else
		lastMissAt = os.clock()
		local effect = colour
		if effect then
			effect.Saturation = HIT.MissDesaturate
			tween(effect, HIT.MissSeconds, { Saturation = 0 }, Enum.EasingStyle.Sine)
		end
		trouble = math.max(trouble, HIT.MissEdge)
		play("Fail")
	end
end

--[[
	A missed lift that hurts (user 2026-12-20: "if any failure animations have it where the lifter is getting hurt like
	for squat when the lifter folds foward, there should be a indication like the screen goes blurry"): the moment the
	bar comes down, the view blurs and clears slowly, a red flash, a jolt of the camera and the crash. Like being hit in
	the battle games (a red-tinted flash and a moment down). `strength` 1 for a bar caught on the safeties (squat folding,
	bench pinned), less for a dropped deadlift.
]]
function LiftJuice.hurt(strength: number)
	local HURT = Config.Hurt
	hurtStarted, hurtStrength = os.clock(), math.clamp(strength, 0, 1)
	flashScreen(HURT.Flash * hurtStrength, HURT.FlashSeconds, HURT.FlashColour)
	trouble = math.max(trouble, HURT.Edge * hurtStrength)
	kickStarted = os.clock()
	if hurtStrength >= 0.8 then
		play("Hurt")
	end
end

-- Photographers' flashes: white dots popping across the lower half of the screen (the crowd), one after another.
local function photoFlashes(count: number)
	local current = screen
	if current == nil or count <= 0 then
		return
	end
	play("Photos")
	local size = current.gui.AbsoluteSize
	for index = 1, count do
		task.delay((index - 1) * 0.11 + math.random() * 0.08, function()
			local dot = current.dots[nextDot]
			nextDot = nextDot % #current.dots + 1
			dot.Position = UDim2.fromOffset(size.X * (0.06 + math.random() * 0.88), size.Y * (0.58 + math.random() * 0.34))
			dot.BackgroundTransparency = 0
			dot.Size = UDim2.fromOffset(22, 22)
			tween(dot, 0.28, { BackgroundTransparency = 1, Size = UDim2.fromOffset(6, 6) })
		end)
	end
end

-- Whether a gui object is on the screen now: it and every one above it visible, its ScreenGui enabled.
local function isShown(item: GuiObject): boolean
	local at: Instance? = item
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("ScreenGui") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

--[[
	A made lift that did something (the server's "moment": NEW BEST!, NEW GYM RECORD!...) on the meet card's own banner
	(MockMeetUI), so nothing new is drawn next to it. When the card shows (it waits for the minigame to clear): the
	banner pops in, takes its tier's look (a best gold, a record purple), its "!" grow with the tier, a new best shows the
	kg gained, and sparks and the photographers' flashes go off.
]]
function LiftJuice.decorateMoment(banner: Frame, label: TextLabel, state: any)
	if typeof(state) ~= "table" or state.phase ~= "Result" or state.verdict ~= "GoodLift" then
		return
	end
	local moment = state.moment
	if typeof(moment) ~= "string" or moment == "" then
		return
	end
	local tier = LADDER.MomentTiers[moment] or 1
	local text = (string.gsub(moment, "!+$", "")) .. string.rep("!", LADDER.Bangs[tier] or 1)
	-- The kg gained only next to NEW BEST (next to "TAKES THE LEAD" it would read as a lead of that much).
	local gain = state.gainKg
	if moment == "NEW BEST!" and typeof(gain) == "number" and gain > 0 then
		text ..= string.format("  +%s KG", (string.gsub(string.format("%.1f", gain), "%.0$", "")))
	end
	local look = LADDER.TierLooks[tier]
	label.Text = text
	banner.BackgroundColor3 = look.slab
	label.TextColor3 = look.text
	ladderToken += 1
	local token = ladderToken
	task.spawn(function()
		local waited = 0
		while not isShown(banner) and waited < LADDER.WaitForCardSeconds do
			waited += task.wait(0.05)
		end
		if token ~= ladderToken or not isShown(banner) then
			return
		end
		local scale = banner:FindFirstChild("LiftJuicePop") :: UIScale?
		if scale == nil then
			local made = Instance.new("UIScale")
			made.Name = "LiftJuicePop"
			made.Parent = banner
			scale = made
		end
		local pop = scale :: UIScale
		pop.Scale = LADDER.PopFrom
		tween(pop, LADDER.PopSeconds + 0.05, { Scale = 1 }, Enum.EasingStyle.Back)
		sparks(centreOf(banner), 6 + tier * 4, look.spark, 150 + tier * 30)
		photoFlashes(LADDER.PhotoFlashes[tier] or 0)
	end)
end
------------------------------------------------------------------------------------------------------------------------
-- Every frame

local function stepScreen(deltaTime: number)
	local current = screen
	if current == nil then
		return
	end
	local goal = if inPhase then targetTrouble else 0
	local rate = if goal > trouble then GRIND.RiseRate else GRIND.FallRate
	trouble += math.clamp(goal - trouble, -rate * deltaTime, rate * deltaTime)
	if trouble < 0.005 and goal == 0 then
		trouble = 0
	end
	-- Danger follows the minigame's closeness to failing; it builds a little slower than it drops.
	local DANGER = Config.Danger
	local wanted = if inPhase then targetDanger else 0
	local step = (if wanted > danger then DANGER.RiseRate else DANGER.FallRate) * deltaTime
	danger += math.clamp(wanted - danger, -step, step)
	local fear = math.max(trouble, danger)
	-- The heartbeat: faster the closer to failing; each beat swells the edges.
	local bpm = GRIND.BeatsPerMinute[1] + (GRIND.BeatsPerMinute[2] - GRIND.BeatsPerMinute[1]) * fear
	beatPhase = (beatPhase + deltaTime * bpm / 60) % 1
	local beat = math.max(0, 1 - beatPhase * 4) -- a quick swell at the start of each beat
	-- (the feeling can end at once, a made lift; what is seen fades out)
	edgesShown = math.max(math.max(trouble, danger * DANGER.EdgeShare) * (1 + GRIND.BeatSwell * beat),
		edgesShown - GRIND.EdgeFadePerSecond * deltaTime, 0)
	setEdges(current, edgesShown)
	local function loop(sound: Sound?, loud: number, speed: number)
		if sound == nil then
			return
		end
		sound.Volume = (Config.Sounds :: any)[string.sub(sound.Name, 11)].volume * loud
		sound.PlaybackSpeed = speed
		if loud > 0.01 and not sound.IsPlaying then
			sound:Play()
		elseif loud <= 0.01 and sound.IsPlaying then
			sound:Stop()
		end
	end
	loop(sounds.Heartbeat, math.clamp((fear - 0.3) / 0.5, 0, 1), 1 + 0.4 * fear)
	-- The danger drone: the sound to escape from, louder and faster the closer to failing.
	local swell = math.clamp((danger - DANGER.SoundFrom) / (1 - DANGER.SoundFrom), 0, 1)
	loop(sounds.DangerLoop, swell ^ 1.3, DANGER.Speed[1] + (DANGER.Speed[2] - DANGER.Speed[1]) * swell)
	-- The blur: the hit of a lift that hurts, fading out; or tunnel vision at the very edge of failure.
	local effect = blur
	if effect then
		local HURT = Config.Hurt
		local sinceHurt = os.clock() - hurtStarted
		local hurtBlur = if sinceHurt < HURT.Seconds then HURT.Blur * hurtStrength * (1 - sinceHurt / HURT.Seconds) ^ 2 else 0
		local fearBlur = DANGER.BlurMax * math.clamp((danger - DANGER.BlurFrom) / (1 - DANGER.BlurFrom), 0, 1)
		effect.Size = math.max(hurtBlur, fearBlur)
		effect.Enabled = effect.Size > 0.05
	end
	if not inPhase then
		return
	end
	-- The hall yells harder, and the bar rattles, while it's hard.
	local now = os.clock()
	local at = lifterAt()
	if at and trouble >= GRIND.CrowdFrom and now - lastShoutAt >= GRIND.CrowdEverySeconds then
		lastShoutAt = now
		local own = liftName and LIFT_SHOUTS[liftName]
		local bank = if own and math.random() < 0.35 then own else GRIND_SHOUTS
		MeetSoundController.playAt(bank[math.random(1, #bank)], at + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)))
	end
	-- (its own plate rattle: the old gym "BarShake" recording was mostly breathing and sounded like wind, user 2026-12-20)
	if trouble >= GRIND.RattleFrom and now - lastRattleAt >= GRIND.RattleEverySeconds then
		lastRattleAt = now
		play("Rattle")
	end
end

-- The camera's tremble and kick, added after every camera script has run...
local function applyCamera()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local now = os.clock()
	local kick = math.clamp(1 - (now - kickStarted) / HIT.KickSeconds, 0, 1)
	local fear = math.max(trouble, danger)
	if fear <= 0.01 and kick <= 0 then
		return
	end
	if now >= trembleNextAt then
		trembleNextAt = now + 1 / GRIND.TrembleRate
		local s, d = GRIND.TrembleStuds * fear, math.rad(GRIND.TrembleDegrees) * fear
		tremble = CFrame.new((math.random() * 2 - 1) * s, (math.random() * 2 - 1) * s, 0)
			* CFrame.Angles((math.random() * 2 - 1) * d, (math.random() * 2 - 1) * d, 0)
	end
	local offset = tremble
	camera.CFrame = camera.CFrame * offset
	applied = offset
	-- The kick: the lens narrows at once and eases back (a quick punch in).
	appliedFov = HIT.KickDegrees * kick * kick
	camera.FieldOfView = math.clamp(camera.FieldOfView - appliedFov, 1, 120)
end

-- ...and taken off again before any of them runs, so none of them ever sees it.
local function undoCamera()
	local camera = Workspace.CurrentCamera
	local offset = applied
	if camera and offset then
		camera.CFrame = camera.CFrame * offset:Inverse()
		camera.FieldOfView = math.clamp(camera.FieldOfView + appliedFov, 1, 120)
	end
	applied = nil
	appliedFov = 0
end

function LiftJuice.start()
	if started or not RunService:IsClient() then
		return
	end
	started = true
	LiftWorldFx.start()
	screen = build()
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "LiftJuiceColour"
	effect.Parent = Workspace.CurrentCamera
	colour = effect
	local blurEffect = Instance.new("BlurEffect")
	blurEffect.Name = "LiftJuiceBlur"
	blurEffect.Size = 0
	blurEffect.Enabled = false
	blurEffect.Parent = Workspace.CurrentCamera
	blur = blurEffect
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if Workspace.CurrentCamera and colour then
			colour.Parent = Workspace.CurrentCamera
		end
		if Workspace.CurrentCamera and blur then
			blur.Parent = Workspace.CurrentCamera
		end
	end)
	for name, sound in pairs(Config.Sounds) do
		if sound.id ~= "" then
			local made = Instance.new("Sound")
			-- (named "LiftJuice_" .. key: the per-frame loop reads its volume back by that key)
			made.Name = "LiftJuice_" .. name
			made.SoundId = sound.id
			made.Volume = sound.volume
			made.Looped = name == "Heartbeat" or name == "DangerLoop"
			made.Parent = SoundService
			sounds[name] = made
		end
	end
	-- This player's bar landing just after their own miss: a lift that hurts (LiftWorldFx hears the server's bar cues).
	LiftWorldFx.onOwnBarDown = function(cue: string)
		if os.clock() - lastMissAt > Config.Hurt.AfterMissSeconds then
			return
		end
		if cue == "BarCaught" then
			LiftJuice.hurt(1)
		elseif string.sub(cue, 1, 7) == "BarThud" then
			LiftJuice.hurt(Config.Hurt.DroppedStrength)
		end
	end
	RunService.RenderStepped:Connect(stepScreen)
	RunService:BindToRenderStep(APPLY_STEP, Enum.RenderPriority.Last.Value + 1, applyCamera)
	RunService:BindToRenderStep(UNDO_STEP, Enum.RenderPriority.First.Value - 1, undoCamera)
end

return LiftJuice
