--!strict
--[[
	CelebrationFx
	Client / Meet

	The celebrations' visual effects (user 2026-11-11: "add vfx to the celebrations, Like a movement/wind affect, more
	chalk, a visible yelling affect, like a shouting visual etc."), drawn by each player's own game for everyone near:
	the server only says who started which celebration and when (CelebrationRemotes), and each celebration lists its
	effects with their moments (CelebrationConfig `fx`):

		Swoosh     wind: white trails off both hands through a fast arm move, with chalk dust shaken off them
		Jump       trails off both feet while they're in the air
		Shout      the shout made visible: rings pulsing out from the mouth with short speed lines, for as long as the
		           roar lasts (the celebrations have no voices: the user's choice)
		Dust       a ring and a puff of dust on the floor at the feet (a stomp, a landing, sitting down)
		KneeDust   a bigger one, with chalk bursting off the knees (landing on the knees)
		ChalkPuff  chalk off the hands (a clap); ChalkBurst a big cloud of it with a flash ring (the record clap)

	Built only from Roblox's own pieces (Trail, ParticleEmitter, engine textures), as the cutscene kit's VFX are
	(References: RobloxKits/CutsceneSkills): white core, the lifter always readable. It also hands the celebrating
	player's own screen to CelebrationCinema.

	Display only: it decides and saves nothing.
	PERFORMANCE: only near the camera (CULL_STUDS); a celebration's emitters and trails exist only while it plays (about
	ten small ones) and are removed after; bursts use Emit, nothing is left emitting.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CelebrationConfig = require(Shared:WaitForChild("Config"):WaitForChild("CelebrationConfig"))
local EntranceConfig = require(Shared:WaitForChild("Config"):WaitForChild("EntranceConfig"))
local StationAnimationConfig = require(Shared:WaitForChild("Config"):WaitForChild("StationAnimationConfig"))
local MuscleMoveAnimations = require(Shared:WaitForChild("Config"):WaitForChild("MuscleMoveAnimations"))
local CelebrationRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("CelebrationRemotes"))

local CelebrationCinema = require(script.Parent:WaitForChild("CelebrationCinema"))
local ActedMoves = require(script.Parent:WaitForChild("ActedMoves"))
local CelebrationCheer = require(script.Parent:WaitForChild("CelebrationCheer"))
local SetTheme = require(script.Parent:WaitForChild("SetTheme"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))

local CelebrationFx = {}

-- Further than this from the camera, no effects (nobody would see them).
local CULL_STUDS = 220
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local WHITE = Color3.fromRGB(255, 252, 240)
-- The dark "ink" behind each white shape, so it reads on a bright room as well as a dark arena (the cutscene kit's
-- rule: white core, dark ink; Studio test 2026-11-11: white alone vanished in the bright lobby).
local INK = Color3.fromRGB(28, 30, 42)
local WIND = Color3.fromRGB(176, 204, 236)
local CHALK = Color3.fromRGB(246, 246, 240)
local DUST = Color3.fromRGB(150, 138, 120)
-- How often the shout pulses (seconds), and a swoosh sheds chalk.
local SHOUT_EVERY = 0.13
local SHED_EVERY = 0.06

local function part(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function attachment(parent: BasePart, name: string, at: CFrame): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.CFrame = at
	made.Parent = parent
	return made
end

local function emitter(parent: Attachment, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Enabled = false
	made.Rate = 0
	made.LightInfluence = 0.2
	for key, value in pairs(props) do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

local function fade(from: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, 1) })
end

local function grow(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

-- A trail between two attachments on a part (only drawn while it moves), off until switched on.
local function trail(on: BasePart, across: Vector3, colour: Color3, lifetime: number): Trail
	local a0 = attachment(on, "FxTrail0", CFrame.new(across))
	local a1 = attachment(on, "FxTrail1", CFrame.new(-across))
	local made = Instance.new("Trail")
	made.Attachment0, made.Attachment1 = a0, a1
	made.Color = ColorSequence.new(colour)
	made.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	made.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
	made.Lifetime = lifetime
	made.MinLength = 0.03
	made.LightEmission = 0.1
	made.LightInfluence = 0.3
	made.FaceCamera = true
	made.Enabled = false
	made.Parent = on
	return made
end

type Kit = {
	hands: { BasePart },
	handTrails: { Trail },
	handChalk: { ParticleEmitter },
	footTrails: { Trail },
	shoutRings: ParticleEmitter?,
	shoutLines: ParticleEmitter?,
	shoutInk: ParticleEmitter?,
	shoutInkLines: ParticleEmitter?,
	floorRing: ParticleEmitter?,
	floorDust: ParticleEmitter?,
	floorAt: Attachment?,
	knees: { ParticleEmitter },
	burstRing: { ParticleEmitter },
	made: { Instance },
}

-- Everything a celebration's effects need, put on the figure before they start (an emitter can't Emit the moment it is
-- made), removed after.
local function prepare(figure: Model): Kit
	local kit: Kit = { hands = {}, handTrails = {}, handChalk = {}, footTrails = {}, knees = {}, burstRing = {}, made = {} }
	local function keep(item: Instance)
		table.insert(kit.made, item)
	end
	for _, name in ipairs({ "LeftHand", "RightHand" }) do
		local hand = part(figure, name)
		if hand then
			table.insert(kit.hands, hand)
			local t = trail(hand, Vector3.new(0.5, 0, 0), WIND, 0.28)
			table.insert(kit.handTrails, t)
			keep(t)
			keep(t.Attachment0 :: Attachment)
			keep(t.Attachment1 :: Attachment)
			local at = attachment(hand, "FxChalk", CFrame.new())
			keep(at)
			table.insert(kit.handChalk, emitter(at, {
				Texture = SMOKE, Color = ColorSequence.new(CHALK), Size = grow(0.35, 1.2), Transparency = fade(0.25),
				Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0.3, 1.2), SpreadAngle = Vector2.new(180, 180),
				Drag = 3, RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360),
			}))
			table.insert(kit.burstRing, emitter(at, {
				Texture = RING, Color = ColorSequence.new(WHITE), Size = grow(0.4, 3.2), Transparency = fade(0.25),
				Lifetime = NumberRange.new(0.3, 0.3), Speed = NumberRange.new(0, 0), LightEmission = 0.6,
				Orientation = Enum.ParticleOrientation.FacingCamera,
			}))
		end
	end
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = part(figure, name)
		if foot then
			local t = trail(foot, Vector3.new(0.45, 0, 0), WIND, 0.24)
			table.insert(kit.footTrails, t)
			keep(t)
			keep(t.Attachment0 :: Attachment)
			keep(t.Attachment1 :: Attachment)
		end
	end
	local head = part(figure, "Head")
	if head then
		-- In front of the mouth (the head's front is -Z).
		local mouth = attachment(head, "FxShout", CFrame.new(0, -0.15, -0.7))
		keep(mouth)
		local function ring(colour: Color3, size: number, transparency: number, offset: number): ParticleEmitter
			return emitter(mouth, {
				Texture = RING, Color = ColorSequence.new(colour), Size = grow(0.7 * size, 5.6 * size),
				Transparency = fade(transparency), Lifetime = NumberRange.new(0.5, 0.5), Speed = NumberRange.new(8, 8),
				SpreadAngle = Vector2.new(0, 0), EmissionDirection = Enum.NormalId.Front,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular, ZOffset = offset, LightInfluence = 0,
			})
		end
		local function lines(colour: Color3, size: number, transparency: number, offset: number): ParticleEmitter
			return emitter(mouth, {
				Texture = SPARK, Color = ColorSequence.new(colour), Size = grow(0.42 * size, 0.16 * size),
				Transparency = fade(transparency), Squash = NumberSequence.new(3), Lifetime = NumberRange.new(0.2, 0.28),
				Speed = NumberRange.new(14, 19), SpreadAngle = Vector2.new(40, 40), EmissionDirection = Enum.NormalId.Front,
				Orientation = Enum.ParticleOrientation.VelocityParallel, ZOffset = offset, LightInfluence = 0,
			})
		end
		kit.shoutRings = ring(WHITE, 1, 0, 0.1)
		kit.shoutInk = ring(INK, 1.08, 0.45, 0)
		kit.shoutLines = lines(WHITE, 1, 0, 0.1)
		kit.shoutInkLines = lines(INK, 1.25, 0.5, 0)
	end
	local root = part(figure, "HumanoidRootPart")
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		local floor = attachment(root, "FxFloor", CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2) + 0.08, 0))
		keep(floor)
		kit.floorAt = floor
		-- Flat on the floor: a particle moving straight up, faced across its motion, lies flat.
		kit.floorRing = emitter(floor, {
			Texture = RING, Color = ColorSequence.new(DUST), Size = grow(0.8, 6), Transparency = fade(0.05),
			Lifetime = NumberRange.new(0.45, 0.45), Speed = NumberRange.new(0.05, 0.05), SpreadAngle = Vector2.new(0, 0),
			EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		})
		kit.floorDust = emitter(floor, {
			Texture = SMOKE, Color = ColorSequence.new(DUST), Size = grow(0.6, 2.2), Transparency = fade(0.3),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(85, 85),
			EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -1.5, 0), Drag = 4,
			Rotation = NumberRange.new(0, 360),
		})
	end
	for _, name in ipairs({ "LeftLowerLeg", "RightLowerLeg" }) do
		local shin = part(figure, name)
		if shin then
			-- At the knee (the top of the shin).
			local knee = attachment(shin, "FxKnee", CFrame.new(0, shin.Size.Y / 2 - 0.2, 0))
			keep(knee)
			table.insert(kit.knees, emitter(knee, {
				Texture = SMOKE, Color = ColorSequence.new(CHALK), Size = grow(0.4, 1.6), Transparency = fade(0.35),
				Lifetime = NumberRange.new(0.6, 1.0), Speed = NumberRange.new(2, 4.5), SpreadAngle = Vector2.new(180, 60),
				Drag = 3.5, Rotation = NumberRange.new(0, 360),
			}))
		end
	end
	return kit
end

local function cleanUp(kit: Kit)
	for _, item in ipairs(kit.made) do
		if item:IsA("Trail") then
			item.Enabled = false
		end
	end
	-- (After the last particles have faded.)
	task.delay(1.6, function()
		for _, item in ipairs(kit.made) do
			item:Destroy()
		end
	end)
end

local function setTrails(trails: { Trail }, on: boolean)
	for _, t in ipairs(trails) do
		t.Enabled = on
	end
end

-- Repeats `step` every `every` seconds for `seconds`, while `alive()`.
local function pulse(seconds: number, every: number, alive: () -> boolean, step: () -> ())
	task.spawn(function()
		local stopAt = os.clock() + seconds
		while os.clock() < stopAt and alive() do
			step()
			task.wait(every)
		end
	end)
end

local function fire(kit: Kit, effect: CelebrationConfig.Fx, alive: () -> boolean)
	local kind, seconds = effect.kind, effect.seconds or 0.4
	if kind == "Swoosh" then
		setTrails(kit.handTrails, true)
		pulse(seconds, SHED_EVERY, alive, function()
			for _, chalk in ipairs(kit.handChalk) do
				chalk:Emit(2)
			end
		end)
		task.delay(seconds, setTrails, kit.handTrails, false)
	elseif kind == "Jump" then
		setTrails(kit.footTrails, true)
		task.delay(seconds, setTrails, kit.footTrails, false)
	elseif kind == "Shout" then
		local rings, lines = kit.shoutRings, kit.shoutLines
		pulse(seconds, SHOUT_EVERY, alive, function()
			if rings then
				rings:Emit(1)
			end
			if lines then
				lines:Emit(5)
			end
			if kit.shoutInk then
				(kit.shoutInk :: ParticleEmitter):Emit(1)
			end
			if kit.shoutInkLines then
				(kit.shoutInkLines :: ParticleEmitter):Emit(5)
			end
		end)
	elseif kind == "Dust" or kind == "KneeDust" then
		local big = kind == "KneeDust"
		if kit.floorRing then
			kit.floorRing:Emit(1)
		end
		if kit.floorDust then
			kit.floorDust:Emit(if big then 22 else 12)
		end
		if big then
			for _, knee in ipairs(kit.knees) do
				knee:Emit(12)
			end
		end
	elseif kind == "ChalkPuff" or kind == "ChalkBurst" then
		local big = kind == "ChalkBurst"
		for _, chalk in ipairs(kit.handChalk) do
			-- A puff that spreads wider than the swoosh's dust.
			chalk.Speed = if big then NumberRange.new(3, 8) else NumberRange.new(1.5, 3.5)
			chalk.Size = if big then grow(0.6, 3.2) else grow(0.35, 1.5)
			chalk:Emit(if big then 60 else 20)
		end
		if big then
			for _, ring in ipairs(kit.burstRing) do
				ring:Emit(1)
			end
		end
		task.delay(0.05, function()
			for _, chalk in ipairs(kit.handChalk) do
				chalk.Speed = NumberRange.new(0.3, 1.2)
				chalk.Size = grow(0.35, 1.2)
			end
		end)
	end
end

local running: { [Model]: number } = {}

-- The celebration's animation playing on `figure` (it reaches each player's game a moment after it starts on the server,
-- later still the first time while it loads), or nil if it hasn't shown up within `wait` seconds.
local function trackOf(figure: Model, animationId: string, wait: number): AnimationTrack?
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return nil
	end
	local stopAt = os.clock() + wait
	repeat
		for _, track in ipairs((animator :: Animator):GetPlayingAnimationTracks()) do
			local animation = track.Animation
			-- (a muscle body plays its own version of the move under another id: MuscleMoveAnimations)
			if animation and MuscleMoveAnimations.sameMove(animation.AnimationId, animationId) and track.TimePosition > 0 then
				return track
			end
		end
		task.wait(0.03)
	until os.clock() > stopAt or figure.Parent == nil
	return nil
end

--[[
	The celebration's own sound track, from the lifter, locked to where its animation is on this player's screen (`clock`),
	not to the server's clock: the animation can start late here while it loads, and the sound must match the moves
	(Studio test 2026-11-11: following the server's clock it ran 0.2 s behind, then 0.5 s ahead, on first plays). Checked
	again once it plays and nudged back if it drifted. Removed when it ends or another celebration replaces it.
]]
local function playSoundtrack(root: BasePart, id: string?, seconds: number, clock: () -> number,
	track: AnimationTrack?, alive: () -> boolean, follow: boolean?, loudness: number?)
	if id == nil then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "CelebrationSoundtrack"
	PlayerSettings.put(sound, "Celebrations")
	sound.SoundId = id
	sound.Volume = CelebrationConfig.SoundtrackVolume * (loudness or 1)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = CelebrationConfig.SoundNear
	sound.RollOffMaxDistance = CelebrationConfig.SoundFar
	sound.Parent = root
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ sound })
		end)
		local at = clock()
		if not alive() or at >= seconds or sound.Parent == nil then
			sound:Destroy()
			return
		end
		sound.TimePosition = math.max(0, at)
		sound:Play()
		task.wait(0.4)
		if track and track.IsPlaying and math.abs(sound.TimePosition - track.TimePosition) > 0.05 then
			sound.TimePosition = track.TimePosition
		end
		while sound.Parent and sound.IsPlaying and alive() do
			-- (`follow`: the clock is an animation's, which can fall behind; only a step anyone would notice is put right)
			if follow and math.abs(sound.TimePosition - clock()) > 0.22 and clock() < seconds then
				sound.TimePosition = math.max(0, clock())
			end
			task.wait(0.1)
		end
		-- (cut short, as a walk's is by the arrival: a short fade, never a click)
		if sound.Parent and sound.IsPlaying then
			TweenService:Create(sound, TweenInfo.new(0.35), { Volume = 0 }):Play()
			task.wait(0.36)
		end
		sound:Destroy()
	end)
end

-- Draws celebration `id`'s effects on `figure`, as of `startedAt` (Workspace:GetServerTimeNow()).
function CelebrationFx.play(id: string, startedAt: number, figure: Model)
	local celebration = CelebrationConfig.get(id)   -- (a celebration or a miss reaction)
	local root = part(figure, "HumanoidRootPart")
	if celebration == nil or root == nil or figure.Parent == nil then
		return
	end
	if (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > CULL_STUDS then
		return
	end
	local token = (running[figure] or 0) + 1
	running[figure] = token
	local function alive(): boolean
		return running[figure] == token and figure.Parent ~= nil
	end
	if celebration.acted then
		-- (a gear set's own: acted live, its sound track in step with the server's clock)
		local quiet = if CelebrationConfig.byId[id] then CelebrationCheer.begin(figure) else function() end
		SetTheme.keep(figure, celebration.from, startedAt, celebration.seconds)
		ActedMoves.play(celebration.acted, startedAt, celebration.seconds, figure, function()
			quiet()
			if running[figure] == token then
				running[figure] = nil
			end
		end)
		task.spawn(playSoundtrack, root, celebration.soundtrack, celebration.seconds, function(): number
			return Workspace:GetServerTimeNow() - startedAt
		end, nil, function(): boolean
			return (running[figure] == nil or running[figure] == token) and figure.Parent ~= nil
		end)
		return
	end
	local kit = prepare(figure)
	-- The hall cheers until it ends (not a miss reaction).
	local settle = if CelebrationConfig.byId[id] then CelebrationCheer.begin(figure) else function() end
	local function stillMine(): boolean
		return (running[figure] == nil or running[figure] == token) and figure.Parent ~= nil
	end
	task.spawn(function()
		-- Everything follows the animation as this screen shows it (the server's clock only if it never shows up).
		local track = trackOf(figure, celebration.animationId, 2.5)
		local function clock(): number
			if track and track.IsPlaying then
				return track.TimePosition
			end
			return Workspace:GetServerTimeNow() - startedAt
		end
		if celebration.kind == "WalkLoop" then
			-- All the way back (user 2026-11-11): its sound loops in step with the looping animation, and its effects come
			-- round again each time, until the animation stops (the server ends it when the lifter is back).
			local period = celebration.seconds
			local sound: Sound? = nil
			if celebration.soundtrack then
				local made = Instance.new("Sound")
				made.Name = "CelebrationSoundtrack"
				PlayerSettings.put(made, "Celebrations")
				made.SoundId = celebration.soundtrack
				made.Volume = CelebrationConfig.SoundtrackVolume
				made.Looped = true
				made.RollOffMode = Enum.RollOffMode.InverseTapered
				made.RollOffMinDistance = CelebrationConfig.SoundNear
				made.RollOffMaxDistance = CelebrationConfig.SoundFar
				made.Parent = root
				pcall(function()
					ContentProvider:PreloadAsync({ made })
				end)
				made.TimePosition = clock() % period
				made:Play()
				sound = made
			end
			-- (A looped track's clock starts again from 0 each round: a jump back means a new round.)
			local lastAt = math.huge
			while alive() and track and track.IsPlaying do
				local at = track.TimePosition % period
				if sound and math.abs(sound.TimePosition - at) > 0.06 and math.abs(sound.TimePosition - at) < period - 0.06 then
					sound.TimePosition = at
				end
				local newRound = at < lastAt - period / 2
				lastAt = at
				if newRound then
					for _, effect in ipairs(celebration.fx) do
						local wait = effect.at - at
						if wait > -0.05 then
							task.delay(math.max(0, wait), function()
								if alive() and track.IsPlaying then
									fire(kit, effect, alive)
								end
							end)
						end
					end
				end
				task.wait(0.1)
			end
			if sound then
				sound:Destroy()
			end
			settle()
			if running[figure] == token then
				running[figure] = nil
			end
			cleanUp(kit)
			return
		end
		-- (The track rings on a little past the moves: it is let finish unless another celebration takes over.)
		playSoundtrack(root, celebration.soundtrack, celebration.seconds, clock, track, stillMine)
		local elapsed = clock()
		for _, effect in ipairs(celebration.fx) do
			local wait = effect.at - elapsed
			if wait > -0.05 then
				task.delay(math.max(0, wait), function()
					if alive() then
						fire(kit, effect, alive)
					end
				end)
			end
		end
		task.delay(math.max(0, celebration.seconds - elapsed) + 0.3, function()
			settle()
			if running[figure] == token then
				running[figure] = nil
			end
			cleanUp(kit)
		end)
	end)
end

-- A gear set's walk out (EntranceConfig `acted`): its scene from the first step to the bar, with the walk's sound, then the
-- arrival's from the moment the server says the lifter is there.
local function playActedEntrance(entrance: EntranceConfig.Entrance, startedAt: number, figure: Model)
	local root = part(figure, "HumanoidRootPart")
	if root == nil or entrance.acted == nil then
		return
	end
	local over = false
	-- (the set's theme starts with the walk; the server's mark on the lifter keeps it going from here)
	SetTheme.keep(figure, entrance.from, startedAt, 2, true)
	local function clock(from: number): () -> number
		return function()
			return Workspace:GetServerTimeNow() - from
		end
	end
	if not ActedMoves.play(entrance.acted, startedAt, EntranceConfig.ActedMostSeconds + entrance.hypeSeconds, figure, function()
		over = true
	end) then
		return
	end
	playSoundtrack(root, entrance.walkSoundtrack, EntranceConfig.ActedMostSeconds, clock(startedAt), nil, function()
		return not over and figure:GetAttribute("ActedArrived") == nil
	end)
	task.spawn(function()
		while not over do
			local arrived = figure:GetAttribute("ActedArrived")
			if typeof(arrived) == "number" then
				playSoundtrack(root, entrance.hypeSoundtrack, entrance.hypeSeconds + 1.5, clock(arrived), nil, function()
					return figure.Parent ~= nil
				end)
				return
			end
			task.wait()
		end
	end)
end

--[[
	A walk-out's hype move (EntranceConfig, user 2026-11-11): its own sound track from the lifter, locked to the move as it
	shows on this screen, like a celebration's. Nothing else to draw.
]]
function CelebrationFx.playHype(entranceId: string, startedAt: number, figure: Model)
	-- (a gear set's own miss comes the same way: its scene over the fail animation, with its sound)
	local setFail = StationAnimationConfig.SetFails[entranceId]
	if setFail then
		local releaseText, lengthText, animationId = string.match(tostring(figure:GetAttribute("ActedFail")), "([%d%.]+),([%d%.]+),(%d*)$")
		local length = tonumber(lengthText) or 5
		-- (one track for every lift: it starts partway in, so that its big moment falls as the bar leaves the hands)
		local ahead = if setFail.soundOut then setFail.soundOut - (tonumber(releaseText) or 1.4) else 0
		local root = part(figure, "HumanoidRootPart")
		-- (the scene and its sound follow the fail animation as it shows here: it can start late while it loads)
		local track = if root and animationId and animationId ~= "" then trackOf(figure, "rbxassetid://" .. animationId, 1.2) else nil
		-- (all the way through: an animation also falls behind the clock when frames are slow)
		local at, moved = 0, os.clock()
		local function timer(): number
			if track == nil then
				return Workspace:GetServerTimeNow() - startedAt
			end
			if track.IsPlaying and track.TimePosition > at then
				at, moved = track.TimePosition, os.clock()
			end
			return at + math.min(os.clock() - moved, if track.IsPlaying then 0.1 else 10)
		end
		SetTheme.keep(figure, setFail.from, startedAt, length)
		if root and ActedMoves.play(setFail.acted, startedAt, length, figure, nil, timer) then
			playSoundtrack(root, setFail.soundtrack, length + ahead + 1, function(): number
				return timer() + ahead
			end, nil, function()
				return figure.Parent ~= nil
			end, true)
		end
		return
	end
	-- (a set's own way off the platform)
	local leave = EntranceConfig.Leaves[entranceId]
	if leave then
		local root = part(figure, "HumanoidRootPart")
		if figure == Players.LocalPlayer.Character then
			CelebrationCinema.stop() -- (it held its last picture for this)
		end
		SetTheme.keep(figure, leave.from, startedAt, leave.seconds)
		if root and ActedMoves.play(leave.acted, startedAt, leave.seconds, figure) then
			playSoundtrack(root, leave.soundtrack, leave.seconds + 1, function(): number
				return Workspace:GetServerTimeNow() - startedAt
			end, nil, function()
				return figure.Parent ~= nil
			end)
		end
		return
	end
	local entrance = EntranceConfig.get(entranceId)
	if entrance and entrance.acted then
		playActedEntrance(entrance, startedAt, figure)
		return
	end
	if entrance and entrance.hypeSoundtrack then
		CelebrationFx.playLockedSound(figure, entrance.hypeAnimationId, entrance.hypeSoundtrack, entrance.hypeSeconds, startedAt)
	end
end

--[[
	A sound track from `figure`, locked to its animation `animationId` as it shows on this screen (the server's clock
	`startedAt` only if it never shows up), like a celebration's. `stopWithTrack`: the sound ends when the animation does
	(an emote cancelled by walking away). Used for walk-out hype moves and emotes (client EmoteWheel).
]]
function CelebrationFx.playLockedSound(figure: Model, animationId: string, soundtrack: string, seconds: number,
	startedAt: number, stopWithTrack: boolean?, loudness: number?)
	local root = part(figure, "HumanoidRootPart")
	if root == nil or figure.Parent == nil then
		return
	end
	if (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > CULL_STUDS then
		return
	end
	task.spawn(function()
		local track = trackOf(figure, animationId, 2.5)
		local function clock(): number
			if track and track.IsPlaying then
				return track.TimePosition
			end
			return Workspace:GetServerTimeNow() - startedAt
		end
		playSoundtrack(root, soundtrack, seconds, clock, track, function()
			if stopWithTrack and track and not track.IsPlaying then
				return false
			end
			return figure.Parent ~= nil
		end, nil, loudness)
	end)
end

function CelebrationFx.start()
	CelebrationCinema.start()
	task.spawn(SetTheme.load)
	SetTheme.watch()
	task.spawn(function()
		local hype = CelebrationRemotes.waitForHypeClient(ReplicatedStorage)
		hype.OnClientEvent:Connect(function(id: any, startedAt: any, figure: any)
			if typeof(id) == "string" and typeof(startedAt) == "number" and typeof(figure) == "Instance" and figure:IsA("Model") then
				CelebrationFx.playHype(id, startedAt, figure)
			end
		end)
	end)
	local remote = CelebrationRemotes.waitForClient(ReplicatedStorage)
	remote.OnClientEvent:Connect(function(id: any, startedAt: any, figure: any, cinematic: any)
		if typeof(id) ~= "string" or typeof(startedAt) ~= "number" or typeof(figure) ~= "Instance" or not figure:IsA("Model") then
			return
		end
		CelebrationFx.play(id, startedAt, figure)
		-- (The camera shots only where the server says: State, not Local or Regional, user 2026-11-12.)
		if cinematic == true and figure == Players.LocalPlayer.Character then
			CelebrationCinema.play(id, startedAt)
		end
	end)
end

return CelebrationFx
