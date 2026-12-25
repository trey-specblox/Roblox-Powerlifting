--!strict
--[[
	ShadowLeaves
	Client / Meet

	How a lifter with the Shadow Step leaves the platform (EntranceConfig.Leaves; user 2026-12-24: "cant just have it where they
	do their celebration then js normally walk out", "there is no unique failure audio no unique scream audio for failing").

		DarkLeave   after a good lift: the fist goes up, the shadow opens, and they sink through the platform looking straight
		            ahead, the fist last. Up again at their waiting spot
		DarkRage    after a miss: it builds in the shoulders, the fist goes up and into the floor, the floor cracks gold, the head
		            comes up and they roar; then the floor gives way under them. Up again at their waiting spot, head low

	The server puts the body at the waiting spot while it is out of sight. The picture is black over that moment for the
	lifter's own player only.
	PERFORMANCE: two or three flat discs, 27 thin strips (the miss), three emitters, one light, for the players near.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local StationAnimationConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, arrive, clamp01, mix = Tools.ease, Tools.arrive, Tools.clamp01, Tools.mix
local pool, lay = ShadowKit.pool, ShadowKit.lay

local ShadowLeaves = {}

-- What both have in common: gone at `gone` (black round it), there again at the waiting spot from `back`.
local function common(context: any, gone: number, back: number)
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local own = figure == Players.LocalPlayer.Character
	local head = figure:FindFirstChild("Head") :: BasePart?
	local made = {
		body = body, k = k, own = own, figure = figure, folder = folder, start = context.base :: CFrame,
		face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any,
		bursts = ShadowKit.bursts(folder, k), hider = ShadowKit.hider(figure), look = ShadowKit.look(folder, k),
		eye = context.base.Position, aim = context.base.Position, scene = nil :: any,
	}
	local comes = pool(folder, "PoolHome")
	local giveBack: ((number) -> ())? = nil
	-- (their own screen: the rack, the spotters and every card out of the picture until the black)
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cleared: { () -> () } = if own and root then { StageClear.rack(root), StageClear.screens() } else {}
	local function putBack()
		for _, back in ipairs(cleared) do
			back()
		end
		table.clear(cleared)
	end
	local done: { [string]: boolean } = {}
	function made.once(name: string, when: boolean, what: () -> ())
		if when and not done[name] then
			done[name] = true
			what()
		end
	end
	function made.film(lens: number)
		if own then
			giveBack = SceneCamera.take(function()
				return made.eye, made.aim, lens
			end)
		end
	end
	-- After `gone`: hidden, then up out of the floor where they wait. Returns true once they are at the waiting spot.
	function made.home(t: number, base: CFrame): boolean
		local held = typeof(Workspace:GetAttribute("ActedHold")) == "number"
		local moved = (base.Position - made.start.Position).Magnitude > 1.5 or (held and t > back - 0.2)
		if own then
			SceneCamera.black(ease(gone - 0.10, gone + 0.16, t) * (1 - ease(if moved then back - 0.15 else 98, if moved then back + 0.25 else 99, t)))
		end
		if t < gone then
			return false
		end
		if not moved or t < back then
			made.hider.hide(false)
			made.look.set(0, 0, base.Position)
			made.bursts.motes(base.Position, 0)
			if moved then
				-- (still the scene's own shot, now of where they come up: the meet's camera is late to follow. From
				-- the open side, in studs for every body: the banner hangs 7 studs in front of the waiting spot)
				made.eye, made.aim = base * V(-8.8, 5.4, -3.6), base * V(0, 3.2 * k, 0)
				putBack()
			end
			return moved
		end
		made.hider.unhide()
		made.once("home", true, function()
			made.bursts.splash(base.Position, 18)
			SceneCamera.shake(0.35, 0.4, base.Position)
		end)
		lay(comes, base.Position, 1.9 * k * arrive(back - 0.1, back + 0.1, t) * (1 - ease(back + 0.45, back + 0.8, t)), 0.10 * k, 1)
		ShadowKit.sink(body, ShadowKit.Deep * k * (1 - clamp01((t - back) / 0.42)) ^ 3)
		return true
	end
	function made.clean()
		putBack()
		made.hider.unhide()
		made.look.clean()
		if giveBack then
			giveBack(0.5)
		end
		if own then
			SceneCamera.black(0)
		end
		SceneFigure.face(made.face, "calm", "calm", 0)
	end
	function made.finish(step: (number, number, number) -> ()): any
		made.scene = { step = step, view = function()
			return made.eye, made.aim
		end, clean = made.clean, over = false, fadeOut = 0.25 }
		return made.scene
	end
	-- The clear side for a low shot from the front (their right 1, or left -1).
	function made.side(eye: (number) -> Vector3): number
		return if ShadowKit.clearSide(made.start.Position + UP * 3.4 * k, { { eye(1) }, { eye(-1) } }, { figure, folder }) == 1 then 1 else -1
	end
	return made
end

-- The arm of `which` hanging low and tense, a fist, `off` studs out from the side.
local function hang(m: any, which: string, off: number, ahead: number)
	local body, k = m.body, m.k
	local out = if which == "Right" then 1 else -1
	local chest: CFrame = body:chest()
	local floor: CFrame = m.start
	body:hand(which, chest * V(out * (body.shoulderOut + (0.42 + off) * k), -1.72 * k, -(0.30 + ahead) * k), floor:VectorToWorldSpace(V(out * 0.8, -0.1, 0.5)),
		floor:VectorToWorldSpace(V(-out * 0.1, -1, -0.25)).Unit, floor:VectorToWorldSpace(V(-out, 0, 0)), 1)
	body:shape(which, "Fist")
end

function ShadowLeaves.DarkLeave(context: any): any
	local GONE, BACK = 1.95, 2.60
	local OPENS, SINKS = 0.35, 0.62
	local m = common(context, GONE, BACK)
	local body, k, floor = m.body, m.k, m.start
	local under = pool(context.folder, "PoolDown")
	local wide: number = body.shoulderOut
	local function eyeAt(side: number): Vector3
		return floor * V(side * 3.4 * k, 2.4 * k, -9.6 * k)
	end
	local side = m.side(eyeAt)
	m.film(48)

	local function step(t: number, _: number, _: number)
		if t >= GONE then
			m.scene.over = m.home(t, body:floor())
			lay(under, floor.Position, 0, 0, 0)
			return
		end
		m.home(t, floor)
		local up = ease(0.02, 0.42, t)
		body:hips(V(0, -0.05 * k, 0), 2, 0, 0)
		body:spine(V(4 * up, 0, 0), V(5 * up, 0, 0))
		body:stand(body.hipOut * 1.2, 0.2 * k, 10)
		hang(m, "Left", 0, 0)
		-- the fist straight up beside the head
		local chest: CFrame = body:chest()
		local hung = chest * V(wide + 0.42 * k, -1.72 * k, -0.30 * k)
		local high = chest * V(wide + 0.10 * k, 3.05 * k, -0.35 * k)
		local by = chest * V(wide + 1.1 * k, 0.6 * k, -1.2 * k)
		local spot = hung:Lerp(by, up):Lerp(by:Lerp(high, up), up)
		local fingers = floor:VectorToWorldSpace(V(-0.05, -1, -0.25)).Unit:Lerp(floor:VectorToWorldSpace(V(0, 0.15, -1)).Unit, math.sin(up * math.pi / 2)):Lerp(UP, up ^ 2).Unit
		body:hand("Right", spot, floor:VectorToWorldSpace(V(1, -0.2, 0.1)), fingers, floor:VectorToWorldSpace(V(-0.7, 0, -0.7)).Unit, 1)
		body:shape("Right", "Fist")
		SceneFigure.face(m.face, "calm", "calm", 0)
		-- down: slow at first, and never stopping
		local u = clamp01((t - SINKS) / (GONE - SINKS))
		local sunk = 8.9 * k * mix(u * u, u, 0.35)
		ShadowKit.sink(body, sunk)
		lay(under, floor.Position, 2.3 * k * arrive(OPENS, OPENS + 0.35, t) * (1 - ease(GONE - 0.10, GONE + 0.05, t)), 0.13 * k, 1)
		m.bursts.motes(floor.Position, 26 * ease(OPENS, SINKS, t) * (1 - ease(GONE - 0.3, GONE, t)))
		SceneCamera.rumble(0.22 * ease(OPENS, SINKS, t), floor.Position)
		m.once("opens", t >= OPENS, function()
			m.bursts.dust(floor.Position, 18)
			SceneCamera.shake(0.6, 0.45, floor.Position)
		end)
		m.once("gone", t >= GONE - 0.12, function()
			m.bursts.splash(floor.Position, 40)
			SceneCamera.shake(0.9, 0.5, floor.Position)
		end)
		if m.own then
			m.look.set(ease(0.1, 0.6, t), 0.9 * ease(OPENS, SINKS, t), floor.Position + UP * 1.2 * k)
		end
		-- the shot comes in and down with them
		local n = ease(0, GONE, t)
		m.eye = eyeAt(side):Lerp(floor * V(side * 2.4 * k, 1.6 * k, -7.4 * k), n)
		m.aim = floor * V(0, mix(3.7, 1.1, ease(SINKS, GONE, t)) * k, 0)
	end
	return m.finish(step)
end

function ShadowLeaves.DarkRage(context: any): any
	local GONE, BACK = 3.66, 4.30
	local UPS, SLAM = 0.62, 1.14
	local ROARS, GIVES = 1.34, 3.30
	local m = common(context, GONE, BACK)
	local body, k, floor = m.body, m.k, m.start
	local under = pool(context.folder, "PoolGives")
	local cracks = ShadowKit.cracks(context.folder, k, 7)
	local wide: number, hipUp: number, hipOut: number = body.shoulderOut, body.hip, body.hipOut
	local function eyeAt(side: number): Vector3
		return floor * V(side * 4.6 * k, 1.5 * k, -8.6 * k)
	end
	local side = m.side(eyeAt)
	m.film(50)

	local function step(t: number, _: number, _: number)
		if t >= GONE then
			m.scene.over = m.home(t, body:floor())
			lay(under, floor.Position, 0, 0, 0)
			cracks(floor.Position, 0, 0)
			if m.scene.over then
				body:turn("Neck", -24 * (1 - ease(BACK + 0.5, BACK + 0.95, t)), 0, 0)
			end
			return
		end
		m.home(t, floor)
		local builds = ease(0, UPS, t)
		local lifted = ease(UPS - 0.12, UPS + 0.22, t)
		local fall = clamp01((t - (SLAM - 0.22)) / 0.22) ^ 2 -- (faster and faster, and dead stop)
		local roar = ease(ROARS - 0.14, ROARS + 0.12, t)
		local spent = ease(GIVES - 0.35, GIVES + 0.05, t)
		local open = roar * (1 - spent)
		local shiver = (0.9 * builds * (1 - fall) + 1.5 * open)
		body:hips(V(0, (-0.05 - 0.10 * builds + 0.16 * lifted * (1 - fall)) * k - 0.45 * hipUp * fall, 0), mix(mix(16 * builds, -6, lifted), mix(46, 16, open), fall), 0, 0)
		body:spine(V(mix(mix(-10 * builds, 12, lifted), mix(-16, 16, open), fall), mix(0, mix(-14, 0, fall), lifted), 0),
			V(mix(mix(-22 * builds, 8, lifted), mix(-30, 24, open), fall), 0, 0))
		body:foot("Left", floor * V(-hipOut * 1.2, 0, -0.50 * hipUp * fall), 0, 10, 0)
		body:foot("Right", floor * V(hipOut * 1.2, 0, 0.40 * hipUp * fall), 0, 10, 62 * fall)
		-- the right fist: at the side, up over the head, into the floor; thrown back open-chested for the roar
		local chest: CFrame = body:chest()
		local hung = chest * V(wide + 0.55 * k, -1.60 * k, -0.45 * k)
		local high = chest * V(wide + 0.35 * k, 2.75 * k, -0.20 * k)
		local by = chest * V(wide + 1.5 * k, 0.5 * k, -0.9 * k)
		local down = floor * V(wide * 0.70, 0.30 * k, -0.62 * hipUp)
		local rises = hung:Lerp(by, lifted):Lerp(by:Lerp(high, lifted), lifted)
		local over = floor * V(wide * 0.9, 4.6 * k, -1.15 * hipUp)
		local strikes = rises:Lerp(over, fall):Lerp(over:Lerp(down, fall), fall)
		for _, which in ipairs({ "Right", "Left" }) do
			local out = if which == "Right" then 1 else -1
			local flung = chest * V(out * (wide + 1.15 * k), -1.30 * k, 0.15 * k)
			local base = if which == "Right" then strikes else hung - chest:VectorToWorldSpace(V((wide + 0.55 * k) * 2, 0, 0))
			local spot = base:Lerp(flung, open)
			local low = floor:VectorToWorldSpace(V(-out * 0.1, -1, -0.2)).Unit
			local points = if which == "Right" then low:Lerp(floor:VectorToWorldSpace(V(0, 0.3, -1)).Unit, math.sin(clamp01(lifted) * math.pi / 2) * (1 - fall)):Lerp(UP, lifted * (1 - fall)).Unit else low
			body:hand(which, spot, floor:VectorToWorldSpace(V(out * 0.9, -0.05, 0.45)), points, floor:VectorToWorldSpace(V(-out, 0, 0.1)), 1)
			body:shape(which, "Fist")
		end
		body:turn("Waist", shiver * math.sin(t * 53), 0, shiver * 0.7 * math.sin(t * 41))
		body:turn("Neck", shiver * 0.6 * math.sin(t * 61), 0, 0)
		if t < ROARS - 0.14 then
			SceneFigure.face(m.face, "worried", "grit", ease(0.05, 0.4, t))
		elseif t < GIVES - 0.35 then
			SceneFigure.face(m.face, "grit", "scream", roar)
		else
			SceneFigure.face(m.face, "scream", "worried", spent)
		end

		-- the floor
		local foot = floor * V(wide * 0.3, 0, -0.3 * hipUp)
		m.once("slam", t >= SLAM, function()
			m.bursts.dust(foot, 50)
			m.bursts.splash(foot, 36)
			SceneCamera.shake(1.5, 0.9, foot)
		end)
		m.once("gives", t >= GIVES, function()
			m.bursts.dust(foot, 40)
			SceneCamera.shake(1.3, 0.7, foot)
		end)
		local breath = 0.72 + 0.28 * math.sin(t * 23)
		cracks(foot, 1 - (1 - clamp01((t - SLAM) / 0.5)) ^ 3, if t >= SLAM then breath * (1 - ease(GIVES, GIVES + 0.2, t)) else 0)
		SceneCamera.rumble(0.12 * builds * (1 - fall) + 0.52 * open, foot)
		lay(under, floor.Position, 4.4 * k * arrive(GIVES - 0.04, GIVES + 0.14, t) * (1 - ease(GONE - 0.06, GONE + 0.05, t)), 0.16 * k, 1)
		local u = clamp01((t - GIVES - 0.06) / (GONE - GIVES - 0.08))
		ShadowKit.sink(body, ShadowKit.Deep * k * u * u)
		m.bursts.motes(foot, 60 * open)
		if m.own then
			m.look.set(ease(0, 0.6, t), (1.1 * math.exp(-math.max(0, t - SLAM) * 3) * fall + 0.8 * open) , foot + UP * 0.9 * k)
		end
		-- the shot: in and down toward the fist, then up into the roar, closer all the time
		local n = ease(0, GIVES, t)
		m.eye = eyeAt(side):Lerp(floor * V(side * 2.7 * k, 1.35 * k, -5.7 * k), n)
		m.aim = floor * V(0, mix(mix(3.6, 1.9, ease(UPS, SLAM + 0.1, t)), 2.9, ease(ROARS - 0.1, ROARS + 0.7, t)) * k - 1.4 * k * ease(GIVES, GONE, t), -0.15 * hipUp)
	end
	return m.finish(step)
end

-- The bar back in the rack, and out from under it (StationAnimationConfig.QuickReracks): their own animation goes on underneath.
local FALLS, UNDER, RISEN = 0.04, 0.18, 0.20
function ShadowLeaves.DarkRack(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local way = StationAnimationConfig.QuickReracks.ShadowStep[tostring(figure:GetAttribute("ActedRack"))]
	local steps = if way then way.steps else {}
	local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
	local bursts, hider = ShadowKit.bursts(folder, k), ShadowKit.hider(figure)
	local goes, comes = pool(folder, "PoolGoes"), pool(folder, "PoolComes")
	local spots: { [string]: Vector3 } = {}
	local done: { [string]: boolean } = {}
	local function step(t: number, _: number, _: number)
		local base: CFrame = body:floor()
		local here = if hips then V(hips.Position.X, base.Position.Y, hips.Position.Z) else base.Position
		local sunk, gone, withBar = 0, false, false
		for i, one in ipairs(steps) do
			local on = one.off + StationAnimationConfig.QuickGapSeconds
			local wide = (if one.bar then 4.1 else 1.9) * k
			if t >= one.off and spots["from" .. i] == nil then
				spots["from" .. i] = here
			end
			if t >= on - 0.09 and (t < on or spots["to" .. i] == nil) then
				spots["to" .. i] = here
			end
			local from, to = spots["from" .. i], spots["to" .. i]
			if from and t < on + 0.05 then
				lay(goes, from, wide * arrive(one.off, one.off + 0.09, t) * (1 - ease(on - 0.12, on + 0.02, t)), 0.10 * k, 1)
			end
			if to and (i == #steps or t < steps[i + 1].off + 0.2) then
				lay(comes, to, wide * arrive(on - 0.09, on, t) * (1 - ease(on + RISEN, on + 0.42, t)), 0.10 * k, 1)
			end
			if t >= one.off + FALLS and t < one.off + UNDER then
				sunk = ShadowKit.Deep * k * clamp01((t - one.off - FALLS) / (UNDER - FALLS)) ^ 2
			elseif t >= one.off + UNDER and t < on then
				gone, withBar, sunk = true, one.bar == true, ShadowKit.Deep * k
			elseif t >= on and t < on + RISEN then
				sunk = ShadowKit.Deep * k * (1 - clamp01((t - on) / RISEN)) ^ 3
			end
			if t >= one.off + UNDER - 0.03 and not done["in" .. i] then
				done["in" .. i] = true
				bursts.splash(from or here, 18)
			end
			if t >= on + 0.02 and not done["out" .. i] then
				done["out" .. i] = true
				bursts.splash(to or here, 24)
				bursts.dust(to or here, if one.bar then 24 else 12)
				SceneCamera.shake(if one.bar then 1.0 else 0.5, 0.5, here)
			end
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
		ShadowKit.sink(body, sunk)
	end
	return { step = step, view = function()
		return body:floor().Position + UP * 5, body:floor().Position
	end, clean = hider.unhide, over = true, fadeOut = 0.1 }
end

return ShadowLeaves
