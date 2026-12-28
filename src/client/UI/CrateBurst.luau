--!strict
--[[
	CrateBurst
	Client / UI

	What a Legendary crate does in the gym (GAME_DESIGN §40.3, the user's own design: "the crate pulls you in ... you get
	thrown out of the chest with the belt on your waist"). CrateOpening has your lifter set the crate down and flip its
	latches; then:

		pullIn    it does NOT open. Quiet; light leaks from under the lid; it jolts, harder, harder still; nothing. Then the
		          lid flies open and your lifter is sucked inside, the camera after them. The set's scene plays.
		throwOut  back in the gym the crate bursts, your lifter flies out of it wearing the piece, lands in a crouch and
		          stands up into the pose their own body is in.

	Your lifter here is a copy on this screen only (SceneFigure), with the real one hidden for those seconds; the real one
	never moves. Other players only see you kneeling at your crate. Everything is made for the moment and removed after.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LavaForgeConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LavaForgeConfig"))
local SceneFigure = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SceneFigure"))

local CrateBurst = {}

local V, rad = Vector3.new, math.rad
local STEP_NAME = "CrateBurstStep"
-- (pullIn, seconds from the latches: the three jolts, the burst, the moment you leave the floor, the whole screen lit)
local JOLTS = { { 0.6, 0.35 }, { 1.0, 0.7 }, { 1.4, 1.0 } }
local BURST, SUCK, LIT = 1.85, 2.3, 3.4
-- (throwOut: the burst, the feet on the floor, standing)
local OUT, LAND, STOOD = 0.22, 0.92, 2.3
local SPARKLE, SMOKE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"

--[[
	The crate, as CrateOpening built it: `model`; `pose` puts it at a CFrame with its lid swung this many degrees; `home` =
	where it sits; `middle` = its centre on the floor and `size` its size, closed; `ahead` = the way the lifter faces it.
]]
export type Crate = {
	model: Model,
	pose: (at: CFrame, lidDegrees: number) -> (),
	home: CFrame,
	middle: Vector3,
	size: Vector3,
	ahead: Vector3,
	colour: Color3,
	-- Its sounds, for a scene that has its own; else the Lava set's.
	tracks: { In: string, Out: string }?,
}

-- (the lifter being dragged in: reeling back from the lid, then arms first)
local REEL = SceneFigure.pose({ ["*Shoulder"] = { 70, 0, 50 }, ["*Elbow"] = { 30 }, ["*Wrist"] = { 0 }, Waist = { 10 }, Neck = { 6 } })
local DRAGGED = SceneFigure.pose({ ["*Shoulder"] = { 158, 0, 14 }, ["*Elbow"] = { 8 }, Waist = { 6 }, Neck = { 26 }, LeftHip = { -12, 0, -10 }, RightHip = { 26, 0, 12 }, LeftKnee = { -30 },
	RightKnee = { -58 }, ["*Ankle"] = { -30 }, Root = { 0 } })

-- Holds the real lifter where they stand while their copy plays (they would be knocked over by it); returns what lets go.
local function holdStill(character: Model): () -> ()
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") or root.Anchored then
		return function() end
	end
	root.Anchored = true
	return function()
		root.Anchored = false
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	end
end

local function sound(id: string, parent: Instance)
	if id ~= "" then
		local one = Instance.new("Sound")
		one.SoundId, one.Volume, one.Parent = id, 1, parent
		one.Ended:Once(function()
			one:Destroy()
		end)
		one:Play()
	end
end

local function ease(from: number, to: number, t: number): number
	local u = math.clamp((t - from) / math.max(to - from, 1e-3), 0, 1)
	return u * u * (3 - 2 * u)
end

-- The fire inside: a glowing bed, its light, and what comes off it.
local function fire(crate: Crate): (BasePart, PointLight, ParticleEmitter, ParticleEmitter)
	local bed = Instance.new("Part")
	bed.Name, bed.Anchored, bed.CanCollide, bed.CanQuery, bed.CanTouch, bed.CastShadow = "CrateFire", true, false, false, false, false
	bed.Material, bed.Color = Enum.Material.Neon, crate.colour
	bed.Size = V(crate.size.X * 0.8, 0.1, crate.size.Z * 0.72)
	bed.CFrame = CFrame.lookAt(crate.middle + V(0, crate.size.Y * 0.62, 0), crate.middle + V(0, crate.size.Y * 0.62, 0) + crate.ahead)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = crate.colour, 14, 0, false, bed
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture, sparks.LightEmission, sparks.Enabled = SPARKLE, 1, false
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), crate.colour)
	sparks.Size, sparks.Lifetime = NumberSequence.new(0.22, 0), NumberRange.new(0.4, 0.9)
	sparks.Speed, sparks.SpreadAngle, sparks.Acceleration = NumberRange.new(7, 15), Vector2.new(35, 35), V(0, -16, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = bed
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture, smoke.LightEmission, smoke.Enabled = SMOKE, 0.15, false
	smoke.Color = ColorSequence.new(Color3.fromRGB(96, 84, 80))
	smoke.Size, smoke.Lifetime = NumberSequence.new(0.7, 2.4), NumberRange.new(1.2, 2)
	smoke.Transparency = NumberSequence.new(0.55, 1)
	smoke.Speed, smoke.SpreadAngle, smoke.Rate = NumberRange.new(1.5, 3), Vector2.new(16, 16), 9
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = bed
	bed.Parent = crate.model
	return bed, light, sparks, smoke
end

-- Runs `step(seconds)` each frame, before it is drawn, until it says it is done. Yields. Slow frames are evened out.
local function play(step: (t: number) -> boolean)
	local t, beat = 0, 1 / 60
	local done, problem = false, nil :: string?
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		beat += (math.min(dt, 1 / 15) - beat) * 0.15
		t += beat
		local ok, finished = pcall(step, t)
		if not ok then
			problem = tostring(finished)
		end
		done = done or not ok or finished
	end)
	while not done do
		RunService.Heartbeat:Wait()
	end
	RunService:UnbindFromRenderStep(STEP_NAME)
	if problem then
		error(problem)
	end
end

--[[
	`eye`, `look` = where the camera is now; `view` moves it. `lit(0..1)` = how much of the screen the light has filled.
	`hands()` = lets the real lifter's animation go on after they are hidden. Yields until the screen is full of light.
]]
function CrateBurst.pullIn(crate: Crate, character: Model, eye: Vector3, look: Vector3, view: (CFrame) -> (), lit: (number) -> ())
	local bed, light, sparks, smoke = fire(crate)
	light.Brightness = 0
	local figure: SceneFigure.Figure? = nil
	local from = (character:FindFirstChild("HumanoidRootPart") :: BasePart).CFrame
	local mouth = crate.middle + V(0, crate.size.Y * 0.75, 0)
	-- (over the open crate, from the lifter's side a little: the camera ends looking straight down into the light)
	local over = mouth + V(0, 2.1, 0) + (eye - look) * V(1, 0, 1) * 0.12
	local burst = false
	local letGo = holdStill(character)
	local began: { [string]: CFrame } = {}
	sound(if crate.tracks then crate.tracks.In else LavaForgeConfig.CrateTrack, game:GetService("SoundService"))
	play(function(t: number): boolean
		-- the crate
		local lid, shake = 0, 0
		for _, one in ipairs(JOLTS) do
			local since = t - one[1]
			if since > 0 and since < 0.34 then
				local kick = one[2] * math.exp(-since * 11)
				lid += 13 * kick
				shake += kick * math.sin(since * 60)
			end
		end
		local leak = 0.25 * ease(0.1, 0.6, t) + 0.35 * ease(1.0, 1.5, t)
		if t >= BURST then
			local u = math.clamp((t - BURST) / 0.16, 0, 1)
			lid = 118 * u * (2 - u)
			leak = 1
			if not burst then
				burst = true
				sparks:Emit(90)
				smoke.Enabled = true
				local copy = SceneFigure.copy(character, 1, Workspace)
				-- (from the very pose they kneel in)
				for _, d in ipairs(character:GetDescendants()) do
					if d:IsA("AnimationConstraint") then
						began[d.Name] = d.Transform
					end
				end
				figure = copy
			end
		else
			lid += 3 * leak
		end
		crate.pose(crate.home * CFrame.new(0, 0.10 * math.abs(shake), 0) * CFrame.Angles(0.03 * shake, 0.05 * shake, 0.05 * shake), lid)
		light.Brightness = 5 * leak + 5 * math.min(1, math.abs(shake))
		bed.Color = crate.colour:Lerp(Color3.fromRGB(255, 236, 190), 0.6 * leak)
		-- your lifter: off the floor, over the lid, in, smaller and smaller
		if figure then
			SceneFigure.hide(character)
			-- thrown back from the lid, feet dug in; then it has them, hands and head first
			local reel = ease(BURST, BURST + 0.28, t)
			local drag = ease(SUCK - 0.05, SUCK + 0.35, t)
			local u = math.clamp((t - SUCK) / (LIT - 0.12 - SUCK), 0, 1)
			local go = u * u * (1.6 - 0.6 * u)
			SceneFigure.legs(figure, 0.42 + 0.05 * math.sin(t * 19), 0, -10 + 26 * drag)
			SceneFigure.blend(figure, REEL, 1)
			for name, joint in pairs(figure.joints) do
				joint.Transform = (began[name] or CFrame.new()):Lerp(joint.Transform, reel)
			end
			SceneFigure.blend(figure, DRAGGED, drag)
			local kick = 18 * math.sin(t * 21) * drag
			SceneFigure.blend(figure, { LeftHip = { kick, 0, -10 }, RightHip = { 14 - kick, 0, 12 } }, 0.5 * drag)
			SceneFigure.face(figure, "calm", "scream", ease(BURST, BURST + 0.15, t))
			local at = from.Position:Lerp(mouth, go) + V(0, 1.1 * math.sin(go * math.pi), 0) - crate.ahead * 0.8 * reel * (1 - go)
			figure.root.CFrame = CFrame.new(at) * from.Rotation * CFrame.Angles(rad(-150 * ease(0, 0.75, go)), 0, 0)
			figure.model:ScaleTo(math.max(0.08, 1 - 0.92 * ease(0.2, 1, go)))
		end
		-- the camera: creeps in while it is quiet, then goes in after them
		local creep, dive = ease(0, BURST, t) * (1 - 0.9 * ease(BURST, SUCK + 0.35, t)), ease(SUCK + 0.35, LIT + 0.15, t)
		local where = eye:Lerp(look + (eye - look) * 0.74 - V(0, 0.5, 0), creep):Lerp(over, dive)
		local at = look:Lerp(crate.middle + V(0, crate.size.Y * 0.6, 0), creep * 0.75):Lerp(look + V(0, 0.9, 0), ease(BURST, SUCK + 0.35, t)):Lerp(mouth, dive)
		view(CFrame.lookAt(where, at, V(0, 1, 0):Lerp(crate.ahead, dive * 0.9)))
		lit(ease(LIT - 0.32, LIT, t))
		return t >= LIT
	end)
	if figure then
		figure.model:Destroy()
	end
	letGo()
	sparks.Enabled, smoke.Enabled = false, false
	crate.model.Parent = nil
end

--[[
	The crate bursts and your lifter, already wearing the piece, is thrown out of it, back to where they stand. `follow(where)`
	is told each frame where they are, for the camera. Returns at once; `done()` is true once their own body has taken over.
]]
function CrateBurst.throwOut(crate: Crate, character: Model, follow: (Vector3) -> ()): () -> boolean
	local finished = false
	local letGo = holdStill(character)
	sound(if crate.tracks then crate.tracks.Out else LavaForgeConfig.OutTrack, game:GetService("SoundService"))
	task.spawn(function()
		local ok, problem = pcall(function()
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
			local bed = crate.model:FindFirstChild("CrateFire") :: BasePart
			local light = bed:FindFirstChildOfClass("PointLight") :: PointLight
			local fires = bed:GetChildren()
			crate.pose(crate.home, 4)
			crate.model.Parent = Workspace
			local figure = SceneFigure.copy(character, 1, Workspace)
			local shown = false
			SceneFigure.legs(figure, 0, 0, 0) -- (measures it at its full size)
			local theirs: { [string]: AnimationConstraint } = {}
			for _, d in ipairs(character:GetDescendants()) do
				if d:IsA("AnimationConstraint") then
					theirs[d.Name] = d
				end
			end
			local side = crate.ahead:Cross(Vector3.yAxis)
			-- (it comes to rest beside them, out of the way of the camera; the other side if there is a wall)
			local clear = RaycastParams.new()
			clear.FilterType = Enum.RaycastFilterType.Exclude
			clear.FilterDescendantsInstances = { character, crate.model, figure.model }
			if Workspace:Raycast(crate.middle + V(0, 1, 0), side * 6, clear) and not Workspace:Raycast(crate.middle + V(0, 1, 0), side * -6, clear) then
				side = -side
			end
			local away = side * 4.1 - crate.ahead * 3.6
			local mouth = crate.middle + V(0, crate.size.Y * 0.8, 0)
			local burst = false
			play(function(t: number): boolean
				-- the crate jumps back from the blow and lies there smoking, its lid open
				local kick = math.clamp((t - OUT) / 0.5, 0, 1)
				local slid = 1 - (1 - kick) ^ 3
				crate.pose(CFrame.new(away * slid + V(0, 1.1 * math.sin(kick * math.pi) * (1 - kick * 0.4), 0)) * crate.home
					* CFrame.Angles(0.35 * math.sin(kick * math.pi), 0.5 * slid, 0), if t < OUT then 4 + 10 * math.random() else 118 - 8 * math.exp(-(t - OUT) * 6) * math.cos((t - OUT) * 22))
				bed.CFrame = CFrame.new(crate.middle + away * slid + V(0, crate.size.Y * 0.62, 0)) * bed.CFrame.Rotation
				light.Brightness = 1 + 9 * math.exp(-math.max(0, t - OUT) * 2.4)
				bed.Color = crate.colour:Lerp(Color3.fromRGB(70, 30, 18), ease(OUT + 0.3, STOOD, t))
				if t >= OUT and not burst then
					burst = true
					for _, e in ipairs(fires) do
						if e:IsA("ParticleEmitter") then
							e:Emit(if e.Texture == SPARKLE then 90 else 14)
							e.Enabled = e.Texture == SMOKE
						end
					end
				end
				-- your lifter: out backwards, down onto both feet, a deep crouch, up
				SceneFigure.hide(character)
				local u = math.clamp((t - OUT) / (LAND - OUT), 0, 1)
				local stand = root.CFrame
				local at = mouth:Lerp(stand.Position, 1 - (1 - u) ^ 1.6) + V(0, 4.2 * math.sin(u * math.pi) * (1 - 0.25 * u), 0)
				local low = ease(LAND - 0.12, LAND + 0.08, t) * (1 - ease(LAND + 0.3, STOOD - 0.4, t))
				local air = 1 - ease(LAND - 0.2, LAND + 0.05, t)
				figure.root.CFrame = CFrame.new(at) * stand.Rotation * CFrame.Angles(rad(46 * air), 0, 0)
				-- (always their full size: a figure grown while it is worn on has its wrist wraps and shorts drawn stretched,
				--  Studio 2026-12-27; inside the crate it is hidden instead, and the flash covers its first frames)
				if t < OUT then
					SceneFigure.hide(figure.model)
				elseif not shown then
					shown = true
					SceneFigure.show(figure.model)
				end
				SceneFigure.legs(figure, 0.66 * low + 0.35 * air, 0, 30 * low - 8 * air)
				SceneFigure.set(figure, "Waist", -10 * low)
				SceneFigure.set(figure, "Neck", 22 * low - 14 * air)
				for _, name in ipairs({ "Left", "Right" }) do
					local out = if name == "Right" then 1 else -1
					SceneFigure.set(figure, name .. "Shoulder", 14 * low + 78 * air, 0, out * (10 + 46 * low + 22 * air))
					SceneFigure.set(figure, name .. "Elbow", 12 + 34 * low + 18 * air)
				end
				-- (then into the very pose their own body is in, so the change to it can't be seen)
				local join = ease(LAND + 0.7, STOOD, t)
				if join > 0 then
					for name, joint in pairs(figure.joints) do
						local real = theirs[name]
						if real then
							joint.Transform = joint.Transform:Lerp(real.Transform, join)
						end
					end
				end
				SceneFigure.face(figure, if t < LAND then "scream" else "wince", if t < LAND + 0.45 then "wince" else "joy",
					if t < LAND + 0.45 then ease(LAND - 0.08, LAND, t) else ease(LAND + 0.45, LAND + 0.7, t))
				follow(at)
				return t >= STOOD
			end)
			SceneFigure.show(character)
			figure.model:Destroy()
		end)
		letGo()
		SceneFigure.show(character)
		if not ok then
			warn("[CrateBurst] " .. tostring(problem))
		end
		finished = true
	end)
	return function(): boolean
		return finished
	end
end

return CrateBurst
