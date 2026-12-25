--!strict
--[[
	EclipseWalk
	Client / Meet

	The walk out THE LONG DARK (user 2026-12-24: "the whole walk out needs to be unique ... there is just no Prescence like its a
	special cutscene"). Our own idea: a lifter who can step through their shadow. No walk at all: one scene, one shot.

		gone      the shadow opens under them where they wait and they drop through it; the picture goes black with them
		the rise  a wide dark pool opens on the platform, the floor trembles, and they come up out of it on one knee, a fist on
		          the floor, head down. The head comes up on the music's hit; they stand
		stomps    three slow heavy steps, each landing shakes the camera, throws dust and leaves a gold-rimmed ripple
		the step  (the server's attribute ActedArrived) down through the shadow and up again at the bar, set. For the squat once
		          more, wider, the bar going with them. The times are the set-up's own (StationAnimationConfig.QuickSetups)

	The server puts the body on the platform while it is out of sight (MeetEntrance.rise, EntranceConfig `rise`; attribute
	ActedRise). Without it (Nationals, behind its curtain) they walk, and every footstep leaves a ripple.

	PERFORMANCE: no models; eighteen flat discs, three emitters, one light and one sound, for the players near.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, arrive, clamp01, mix = Tools.ease, Tools.arrive, Tools.clamp01, Tools.mix
local pool, lay = ShadowKit.pool, ShadowKit.lay

local ARRIVED = "ActedArrived"
local SECOND_STEP_SOUND = "rbxassetid://118257382698987"
-- A step, in seconds: from `off` the pool opens and they fall; from UNDER they are out of sight; from RISES before `on` the
-- next pool opens, and RISEN after `on` they stand.
local FALLS, UNDER, RISES, RISEN, SHUTS = 0.04, 0.18, 0.09, 0.20, 0.50
local RIPPLES, STRIDE, RIPPLE_SECONDS = 6, 2.1, 1.0

-- THE RISE, in seconds (EntranceConfig `rise`: the body is moved at 0.80 and the whole of it is 7.25). The music's hits are at
-- LOOKS and at the last landing (art/scripts/make_eclipse_sound.py).
local GONE, SHOWN = 0.50, 1.35
local OPENS, COMES, KNEELS = 1.15, 1.50, 3.05
local LOOKS, STANDS, STOOD = 3.30, 3.72, 4.62
local LANDS = { 5.38, 6.18, 6.98 }
local SWING = 0.52 -- (how long a foot is off the floor)
local PACE = 1.9 -- (studs a stride)

local EclipseWalk = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function DarkWalk(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local head = figure:FindFirstChild("Head") :: BasePart?
	local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any

	type Ripple = { pool: Pool, at: Vector3, born: number }
	local ripples: { Ripple } = {}
	for i = 1, RIPPLES do
		ripples[i] = { pool = pool(folder, "Ripple" .. i), at = Vector3.zero, born = -10 }
	end
	local leaves, comes = pool(folder, "PoolLeaves"), pool(folder, "PoolComes")
	local bursts = ShadowKit.bursts(folder, k)
	local hider = ShadowKit.hider(figure)
	local soundAt = Tools.spot(folder, "StepSound")
	local second = Instance.new("Sound")
	second.Name, second.SoundId, second.Volume, second.RollOffMaxDistance, second.RollOffMinDistance = "ShadowStep", SECOND_STEP_SOUND, 0.8, 160, 14
	second.Parent = soundAt

	local done: { [string]: boolean } = {}
	local function once(name: string, when: boolean, what: () -> ())
		if when and not done[name] then
			done[name] = true
			what()
		end
	end

	-- The steps: gone at `off`, there again at `on` (seconds after ActedArrived).
	type Step = { off: number, on: number, from: Vector3?, to: Vector3?, bar: boolean }
	local steps: { Step }? = nil
	local function stepsOf(): { Step }
		local said = figure:GetAttribute("ActedSteps")
		local lift = if typeof(said) == "string" then said else "Squat"
		local list: { Step }, at = {}, 0
		for i, part in ipairs(StationAnimationConfig.QuickSetups.ShadowStep[lift]) do
			table.insert(list, { off = at, on = at + StationAnimationConfig.QuickGapSeconds, from = nil, to = nil,
				bar = i > 1 and part.from > StationAnimationConfig.Setups[lift].barHeldAt })
			at += StationAnimationConfig.QuickGapSeconds + part.seconds
		end
		return list
	end

	local sunk = 0 -- (studs the body is under its own place now)
	-- The spot on the floor under the hips: the set-up's walking is in the animation, not in the root part.
	local function under(base: CFrame): Vector3
		return if hips then V(hips.Position.X, base.Position.Y, hips.Position.Z) else base.Position
	end

	local nextRipple = 0
	-- THE RISE ---------------------------------------------------------------------------------------------
	local own = figure == Players.LocalPlayer.Character
	local rises = figure:GetAttribute("ActedRise") ~= nil
	local scene: any = nil -- (the returned table: `over` is off while the scene poses the whole body)
	local setOff: Vector3 = context.base.Position
	local look = ShadowKit.look(folder, k)
	local big = pool(folder, "PoolRise")
	local giveBack: ((number) -> ())? = nil
	local rackBack: (() -> ())? = nil -- (the rack stands between the camera and the last stomps)
	local floorNow: CFrame = context.base
	local travelled = 0
	local side, eyeNow, aimNow = 1, Vector3.zero, Vector3.zero
	local wide: number = body.shoulderOut
	local hipUp: number = body.hip

	-- How far on they are (studs), and how deep the hips drop into each landing.
	local function pace(t: number): (number, number)
		local on, dip = 0, 0
		for i, land in ipairs(LANDS) do
			on += (if i == 1 then 0.5 else 1) * PACE * ease(land - SWING, land + 0.20, t)
			dip += math.exp(-((t - land - 0.09) / 0.12) ^ 2)
		end
		return on, dip
	end
	local function foot(which: string, t: number, on: number)
		-- (right, left, right: where this foot is, and how high)
		local z, lift = 0, 0
		for i, land in ipairs(LANDS) do
			if (i % 2 == 1) == (which == "Right") then
				local u = clamp01((t - land + SWING) / SWING)
				z = mix(z, i * PACE, u * u * (3 - 2 * u))
				lift += math.sin(math.min(u ^ 0.8, 1) * math.pi) * 0.85 * k * (if u < 1 then 1 else 0)
			end
		end
		return z, lift, 34 * clamp01((on - z) / (0.95 * k)) * (if lift > 0.02 then 0.6 else 1)
	end

	local function poseRise(t: number)
		local kneel = 1 - ease(STANDS, STOOD, t)
		local on, dip = pace(t)
		travelled = on
		local shiver = 0.5 * ease(COMES, KNEELS, t) * kneel
		local head = ease(LOOKS - 0.16, LOOKS + 0.10, t)
		local walks = ease(STOOD - 0.1, STOOD + 0.4, t)
		local sway = 0
		for i, land in ipairs(LANDS) do
			sway += (if i % 2 == 1 then 1 else -1) * math.exp(-((t - land) / 0.26) ^ 2)
		end
		body:hips(V(0, -0.45 * hipUp * kneel - (0.05 + 0.20 * dip) * k, -on), 40 * kneel + 8 * walks + 5 * dip, 0, -2.5 * sway)
		-- (the head hangs, then comes up and stays on whoever is in front, the chest still low)
		body:spine(V(-14 * kneel - 3 * walks, 5 * sway, 0), V(mix(-34, 40, head) * kneel + (8 * walks + 2) * head, -4 * sway, 0))
		local fz, fl, ft = foot("Left", t, on)
		local hipOut: number = body.hipOut
		body:foot("Left", floorNow * V(-hipOut * 1.15, 0, -mix(fz, 0.50 * hipUp, kneel)), fl, 10, ft)
		fz, fl, ft = foot("Right", t, on)
		body:foot("Right", floorNow * V(hipOut * 1.15, 0, -mix(fz, -0.40 * hipUp, kneel)), fl, 10, mix(ft, 62, kneel))
		-- the arms: the right fist on the floor and the left forearm over the knee, then low and heavy at the sides
		local chest: CFrame = body:chest()
		for _, which in ipairs({ "Right", "Left" }) do
			local out = if which == "Right" then 1 else -1
			local swing = -out * sway * 0.75 * k
			local hang = chest * V(out * (wide + 0.42 * k), -1.72 * k, -0.30 * k - swing)
			local floorSpot = floorNow * (if which == "Right" then V(wide * 0.75, 0.30 * k, -0.56 * hipUp) else V(-hipOut * 1.5, 0.56 * hipUp, -0.66 * hipUp))
			local spot = hang:Lerp(floorSpot, kneel)
			local down = (floorNow:VectorToWorldSpace(V(-out * 0.1, -1, -0.25 * (1 - kneel)))).Unit
			local across = floorNow:VectorToWorldSpace(V(-1, -0.1, -0.35)).Unit
			local fingers = if which == "Right" then down else down:Lerp(across, kneel).Unit
			local palm = floorNow:VectorToWorldSpace(if which == "Right" then V(-1, 0, 0.2) else V(1, 0, 0):Lerp(V(0, -1, 0), kneel))
			body:hand(which, spot, floorNow:VectorToWorldSpace(V(out * 0.8, -0.1, 0.5)), fingers, palm, 1)
			body:shape(which, if which == "Right" or kneel < 0.4 then "Fist" else nil)
		end
		local up = ShadowKit.Deep * k * (1 - ease(COMES, KNEELS, t))
		ShadowKit.sink(body, up)
		if shiver > 0 then
			body:turn("Waist", shiver * math.sin(t * 47), 0, shiver * 0.6 * math.sin(t * 39))
		end
		SceneFigure.face(face, "settled", "grit", ease(LOOKS - 0.10, LOOKS + 0.06, t) * (1 - ease(STANDS + 0.2, STOOD, t)))
	end

	-- The shot: low in front of them and to one side, coming in as they rise, then going ahead of them as they come on.
	local function shotAt(t: number, on: number): (Vector3, Vector3)
		local near = ease(SHOWN - 0.4, LOOKS + 0.5, t)
		local walk = ease(STOOD - 0.6, LANDS[3] + 0.2, t)
		local ahead, across = mix(mix(8.6, 5.6, near), 7.6, walk) * k + on, mix(mix(8.2, 4.6, near), 4.4, walk) * k
		local eye = floorNow * V(side * across, mix(mix(2.6, 1.0, near), 1.5, walk) * k, -ahead)
		local aim = floorNow * V(0, mix(mix(0.7, 2.7, ease(COMES + 0.4, KNEELS, t)), 3.1, ease(STANDS, STOOD, t)) * k, -on)
		return eye, aim
	end

	local function rise(t: number, dt: number, base: CFrame)
		local moved = (flat(base.Position - setOff)).Magnitude > 1.5 or (typeof(Workspace:GetAttribute("ActedHold")) == "number" and t > 0.8)
		if t < COMES or not moved then
			-- gone from where they waited
			local open = 1.9 * k * arrive(0, 0.16, t) * (1 - ease(GONE + 0.05, GONE + 0.25, t))
			lay(leaves, if hips and t < GONE then V(hips.Position.X, setOff.Y, hips.Position.Z) else setOff, open, 0.10 * k, 1)
			local u = clamp01((t - 0.10) / (GONE - 0.10))
			ShadowKit.sink(body, ShadowKit.Deep * k * u * u)
			once("goes", t >= GONE - 0.06, function()
				bursts.splash(setOff, 18)
				SceneCamera.shake(0.4, 0.35, setOff)
			end)
			if t >= GONE then
				hider.hide(false)
			end
		end
		if own then
			SceneCamera.black(ease(0.34, 0.62, t) * (1 - ease(if moved then SHOWN - 0.40 else 99, if moved then SHOWN + 0.10 else 100, t)))
		end
		if not moved then
			return
		end
		once("there", true, function()
			floorNow = base
			-- (whichever side of them is clear, all the way)
			local chest = base.Position + UP * 3.5 * k
			local places = {}
			for i, s in ipairs({ 1, -1 }) do
				side = s
				local a1 = shotAt(SHOWN, 0)
				local a2 = shotAt(LANDS[3], 2.5 * PACE)
				places[i] = { a1, a2 }
			end
			side = if ShadowKit.clearSide(chest, places, { figure, folder }) == 1 then 1 else -1
			if own then
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, 52
				end)
				local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- (and the cards: the attempt's lay over the lifter's legs at a Local meet; SKIP sits on MeetCinema and stays)
				local rackIn = if root then StageClear.rack(root) else nil
				local screensIn = StageClear.screens("MeetCinema")
				rackBack = function()
					if rackIn then
						rackIn()
					end
					screensIn()
				end
			end
		end)
		if t >= COMES then
			hider.unhide()
			poseRise(t)
		end
		eyeNow, aimNow = shotAt(t, travelled)
		-- the pool, and everything round it
		local middle = floorNow.Position
		local shut = ease(STANDS + 0.1, STOOD, t)
		lay(big, middle, 4.4 * k * arrive(OPENS, OPENS + 0.9, t) * (1 - shut), (0.10 + 0.10 * ease(LOOKS - 0.1, LOOKS, t)) * k, 1)
		bursts.motes(middle, 34 * ease(OPENS, KNEELS, t) * (1 - ease(STOOD, STOOD + 0.6, t)))
		if own then
			local calm = 1 - ease(7.0, 7.25, t)
			look.set(ease(OPENS - 0.3, OPENS + 0.6, t) * calm, (0.5 * ease(OPENS, KNEELS, t) + 1.2 * math.exp(-math.max(0, t - LOOKS) * 2.4) * ease(LOOKS - 0.05, LOOKS, t)) * (1 - shut),
				middle + UP * 1.2 * k)
		end
		SceneCamera.rumble(0.34 * ease(OPENS, KNEELS - 0.3, t) * (1 - ease(KNEELS, KNEELS + 0.25, t)), middle)
		once("looks", t >= LOOKS, function()
			bursts.splash(middle, 46)
			bursts.dust(middle, 34)
			SceneCamera.shake(1.15, 0.8, middle)
		end)
		for i, land in ipairs(LANDS) do
			once("land" .. i, t >= land, function()
				local which = if i % 2 == 1 then 1 else -1
				local at = floorNow * V(which * body.hipOut * 1.15, 0, -i * PACE)
				nextRipple = nextRipple % RIPPLES + 1
				ripples[nextRipple].at, ripples[nextRipple].born = at, t
				bursts.dust(at, 18 + 6 * i)
				SceneCamera.shake(0.62 + 0.18 * i, 0.55, at)
			end)
		end
	end

	local came: Vector3? = nil
	local heading: Vector3 = context.base.LookVector
	local far, stepped = 0, 0
	local heldAt: number? = nil -- (Studio only)
	local function step(t: number, _dt: number, real: number)
		local base: CFrame = body:floor()
		local here = base.Position
		if came then
			local moved = flat(here - came)
			if moved.Magnitude > 1e-3 and moved.Magnitude < 3 then
				far += moved.Magnitude
				heading = heading:Lerp(moved.Unit, math.min(1, real * 6)).Unit
			end
		end
		came = here
		local at = figure:GetAttribute(ARRIVED)
		local tau = if typeof(at) == "number" then math.max(Workspace:GetServerTimeNow() - at, 0) else nil
		local held = Workspace:GetAttribute("ActedHold")
		if tau and typeof(held) == "number" and RunService:IsStudio() then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end

		-- The ripples: one a step, left and right in turn ----------------------------------------------------
		if tau == nil and not rises and far >= (stepped + 1) * STRIDE * k then
			stepped += 1
			nextRipple = nextRipple % RIPPLES + 1
			local side = if stepped % 2 == 0 then 1 else -1
			ripples[nextRipple].at, ripples[nextRipple].born = here + heading:Cross(UP) * side * 0.42 * k, t
		end
		for _, one in ipairs(ripples) do
			local u = clamp01((t - one.born) / RIPPLE_SECONDS)
			lay(one.pool, one.at, (0.25 + (if rises then 2.1 else 0.95) * (1 - (1 - u) ^ 3)) * k, 0.06 * k, if u < 1 then 0.85 * (1 - ease(0.35, 1, u)) else 0)
		end

		if tau == nil and rises then
			if scene then
				-- (their own waiting stance until they are gone, the whole pose the scene's from then on)
				scene.over = t < GONE
			end
			rise(t, _dt, base)
			return
		end
		if tau == nil then
			body:turn("Neck", -7 * ease(0, 0.5, t), 0, 0)
			return
		end

		-- The steps through the shadow -----------------------------------------------------------------------
		local a: number = tau
		if rises then
			-- (still where the last stomp left them until the server has them at the bar)
			local there = flat(base.Position - floorNow.Position).Magnitude > 1.5
			if scene then
				scene.over = there or a > UNDER
			end
			if not there and a < UNDER then
				poseRise(99)
			end
			once("back", a > 0.02, function()
				bursts.motes(here, 0)
				look.set(0, 0, here)
			end)
			-- (one cut, as they vanish: the way back to the meet's camera leads through the bar)
			once("cut", a >= UNDER, function()
				if giveBack then
					giveBack(0.01)
				end
				if rackBack then
					rackBack()
					rackBack = nil
				end
			end)
		end
		steps = steps or stepsOf()
		local deep = ShadowKit.Deep * k
		sunk = 0
		local gone, withBar = false, false
		for i, one in ipairs(steps :: { Step }) do
			local wide = (if one.bar then 4.1 else 1.9) * k
			if a >= one.off and one.from == nil then
				one.from = under(base)
			end
			-- (followed until they are seen: the server's change of place can reach this screen a little late)
			if a >= one.on - RISES and (a < one.on or one.to == nil) then
				one.to = under(base)
			end
			local last = i == #(steps :: { Step })
			if one.from and a < one.on + 0.05 then
				lay(leaves, one.from, wide * arrive(one.off, one.off + 0.09, a) * (1 - ease(one.on - 0.12, one.on + 0.02, a)), 0.10 * k, 1)
			elseif a >= one.on + 0.05 and (last or a < (steps :: { Step })[i + 1].off) then
				lay(leaves, here, 0, 0, 0)
			end
			if one.to and a < one.on + SHUTS + 0.05 then
				lay(comes, one.to, wide * arrive(one.on - RISES, one.on, a) * (1 - ease(one.on + RISEN, one.on + SHUTS, a)), 0.10 * k, 1)
			elseif one.to then
				lay(comes, here, 0, 0, 0)
			end
			if a >= one.off + FALLS and a < one.off + UNDER then
				local u = clamp01((a - one.off - FALLS) / (UNDER - FALLS))
				sunk = deep * u * u
			elseif a >= one.off + UNDER and a < one.on then
				gone, withBar, sunk = true, one.bar, deep
			elseif a >= one.on and a < one.on + RISEN then
				sunk = deep * (1 - clamp01((a - one.on) / RISEN)) ^ 3
			end
			once("off" .. i, a >= one.off, function()
				if i > 1 then
					soundAt.CFrame = CFrame.new(here)
					second:Play()
				end
			end)
			once("in" .. i, a >= one.off + UNDER - 0.03, function()
				bursts.splash(one.from or here, 16)
				SceneCamera.shake(if one.bar then 0.55 else 0.35, 0.35, here)
			end)
			once("out" .. i, a >= one.on + 0.02, function()
				bursts.splash(one.to or here, 26)
				bursts.dust(one.to or here, if one.bar then 26 else 14)
				SceneCamera.shake(if one.bar then 1.1 else 0.7, 0.55, here)
			end)
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
		ShadowKit.sink(body, sunk)
		SceneFigure.face(face, "calm", "grit", ease(0.3, 0.5, a) * (1 - ease(1.7, 2.1, a)))
	end

	-- (the walk out has its own camera work; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		local base: CFrame = body:floor()
		if rises and eyeNow ~= Vector3.zero then
			return eyeNow, aimNow
		end
		return base * V(4.2 * k, 4.0 * k, -12.5 * k), base * V(0, 3.2 * k, 0)
	end

	local function clean()
		hider.unhide()
		look.clean()
		if giveBack then
			giveBack(0.6)
		end
		if rackBack then
			rackBack()
		end
		if own then
			SceneCamera.black(0)
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene = { step = step, view = view, clean = clean, over = true, fadeOut = 0.35 }
	return scene
end

EclipseWalk.DarkWalk = DarkWalk

return EclipseWalk
