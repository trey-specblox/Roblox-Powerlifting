--!strict
--[[
	SenpuWalk
	Client / Meet

	The walk out MANY HANDS of the Gold Gale set (user 2026-12-24: "I love the idea of the clones loading the bar ... the loaders
	poof and gets replaced with the clones"). No walk: one scene, two shots.

		the signs   where they wait: the headband tied tight, three quick hand signs
		the loaders one after another they go up in smoke, and copies of the lifter stand there with the plates in their arms
		the bar     two run in from both sides and slam their plates on; the third comes late and gets a look for it
		the drop    the lifter goes up in smoke where they wait and falls out of another puff onto the platform, a fist down; the
		            head comes up, they stand, and behind them two of the copies bump fists
		the set-up  (the server's attribute ActedArrived) two puffs and they are under the bar, which they unrack themselves. The
		            copies are their spotters from here on (SenpuKit.spot); at the deadlift, which has none, they burst

	The server puts the body on the platform while it is out of sight (MeetEntrance.rise; attributes ActedBar, ActedSpot).
	Without it (Nationals, through its curtain) they walk while the copies load.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Puff = require(WorldFolder:WaitForChild("Puff"))
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local MeetSpotterAnimator = require(script.Parent:WaitForChild("MeetSpotterAnimator"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, arrive, clamp01, mix = Tools.ease, Tools.arrive, Tools.clamp01, Tools.mix

-- In seconds (EntranceConfig `rise`: moved at 6.05, 9.2 in all; the music's hits: art/scripts/make_senpu_sound.py)
local TIED, SIGNS, CUT = 0.98, { 1.12, 1.40, 1.68 }, 2.10
local PUFFS = { 2.50, 2.90, 3.30 }
local LEAVES = { 2.85, 3.20, 4.00 }
local SLAMS = { 4.30, 4.62, 5.55 }
local GOES, APPEARS, LANDS, LOOKS, STANDS, STOOD, BUMP = 5.92, 6.42, 6.82, 7.25, 7.55, 8.10, 8.45
local STOPS = 0.30 -- (a runner is at the bar this long before the slam)

local SenpuWalk = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

-- The bar this lifter walks out to: the nearest one to where the server says, or a loaded bar of our own (the admin's
-- WATCH button plays the walk in the open hall).
local function barOf(context: any): (Instance?, Vector3?)
	local figure: Model = context.figure
	local said = figure:GetAttribute("ActedBar")
	local near: Vector3? = if figure:GetAttribute("ActedRise") == true and typeof(said) == "CFrame" then said.Position + said.LookVector * 6 else nil
	if near == nil then
		local spotters = SenpuKit.spottersNear(context.base.Position, 110)
		local best, least = nil :: Instance?, math.huge
		for _, one in ipairs(spotters) do
			local link = one:FindFirstChild("SpotterRack")
			local rack = if link and link:IsA("ObjectValue") then link.Value else nil
			local far = (one:GetPivot().Position - context.base.Position).Magnitude
			if rack and far < least then
				best, least = rack:FindFirstChild("Barbell"), far
			end
		end
		return best, nil
	end
	local best, least = nil :: Instance?, 9
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(near, 9, OverlapParams.new())) do
		local rack = part:FindFirstAncestor("CompetitionRack")
		local bar = rack and rack:FindFirstChild("Barbell")
		local shaft = bar and bar:FindFirstChild("Bar_Shaft")
		if shaft and shaft:IsA("BasePart") then
			local far = flat(shaft.Position - near).Magnitude
			if far < least then
				best, least = bar, far
			end
		end
	end
	if best == nil and typeof(said) == "CFrame" then
		local demo = context.prop("DemoBar", 1)
		if demo then
			demo:PivotTo(CFrame.new(said.Position + said.LookVector * 6.2 + UP * 1.1) * said.Rotation)
			return demo, said.Position
		end
	end
	return best, near
end

local function ManyHands(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local wide: number = body.shoulderOut
	local own = figure == Players.LocalPlayer.Character
	local rises = figure:GetAttribute("ActedRise") == true
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	local hider = ShadowKit.hider(figure)
	local tails, tailsRest = SenpuKit.tails(figure)
	local crew = SenpuKit.crew(figure)
	SenpuKit.act(crew)

	local start: CFrame = context.base
	local barbell = barOf(context)
	local frame: CFrame?, loads: { SenpuKit.Load } = nil, {}
	if barbell then
		frame, loads = SenpuKit.loads(barbell, folder)
	end
	local saidSpot, saidBar = figure:GetAttribute("ActedSpot"), figure:GetAttribute("ActedBar")
	local spot: CFrame = if rises and typeof(saidSpot) == "CFrame" then saidSpot else start
	local floorY = if rises and typeof(saidBar) == "CFrame" then saidBar.Position.Y elseif frame then frame.Y - 1.1 else start.Y
	local along: Vector3 = if frame then flat(frame.XVector).Unit else start.RightVector
	local middle: Vector3 = if frame then V(frame.X, floorY, frame.Z) else (start * V(0, 0, -8))
	-- (from the bar away from the lifter's side)
	local back = along:Cross(UP)
	if back:Dot(flat(spot.Position - middle)) > 0 then
		back = -back
	end
	local spotters = if frame then SenpuKit.spottersNear(middle, 40, barbell and barbell.Parent) else {}

	-- Where each copy comes out of its puff, and where it stands at the bar ------------------------------------
	type Runner = { from: Vector3, bend: Vector3, goal: Vector3, look: Vector3, rest: Vector3, load: any }
	local runners: { Runner } = {}
	for i = 1, 3 do
		local side = if i == 2 then 1 else -1
		local from = middle + along * side * (if i == 3 then 11 else 9.5) + back * (if i == 3 then 0.5 else 3)
		local one = spotters[i]
		if one then
			local root, feet = MeetSpotterAnimator.standing(one)
			if root then
				from = V(root.X, feet, root.Z)
			end
		end
		local load = loads[i]
		local reach = if load then load.middle else side * 6
		local goal = middle + along * (reach + side * 2.0 * k)
		local bend = goal + along * side * 3.4 + back * 1.6
		runners[i] = { from = from, bend = bend, goal = goal, look = along * -side, rest = goal + along * side * 0.9 + back * (if i == 1 then 2.3 * k else 0.2), load = load }
	end

	local function curve(r: Runner, u: number): Vector3
		return (r.from:Lerp(r.bend, u)):Lerp(r.bend:Lerp(r.goal, u), u)
	end
	local lengths: { number } = {}
	for i, r in ipairs(runners) do
		local far, was = 0, r.from
		for j = 1, 10 do
			local at = curve(r, j / 10)
			far += (at - was).Magnitude
			was = at
		end
		lengths[i] = far
	end

	local function poseRunner(i: number, t: number)
		local clone = crew.clones[i]
		local r = runners[i]
		if clone == nil or not clone.shown then
			return
		end
		local b = clone.body
		local stop = SLAMS[i] - STOPS
		local slammed = t >= SLAMS[i]
		local u = clamp01((t - LEAVES[i]) / (stop - LEAVES[i]))
		u = mix(u, u * u * (3 - 2 * u), 0.5)
		local at, look, fast = curve(r, u), r.look, 0
		if u > 0 and u < 1 then
			local way = curve(r, math.min(u + 0.03, 1)) - curve(r, math.max(u - 0.03, 0))
			look = flat(way).Unit:Lerp(r.look, ease(0.72, 1, u))
			fast = math.min(1, u * 8, (1 - u) * 6)
		elseif u <= 0 then
			look = flat(r.bend - r.from).Unit
		end
		-- (after the slam: a step out of the way, and round to whoever is of interest)
		local aside = ease(SLAMS[i] + 0.35, SLAMS[i] + 0.95, t)
		local target = if t < GOES and i < 3 then flat(runners[3].goal - r.rest) elseif i == 1 then flat(runners[3].rest - r.rest) elseif i == 3 then flat(runners[1].rest - r.rest) else flat(spot.Position - r.rest)
		if slammed then
			at = r.goal:Lerp(r.rest, aside)
			local turned = r.look:Lerp(target.Unit, ease(SLAMS[i] + 0.5, SLAMS[i] + 1.1, t))
			look = if turned.Magnitude > 0.1 then turned else r.look
			fast = 0.35 * math.sin(aside * math.pi)
		end
		local floor = CFrame.lookAlong(V(at.X, mix(r.from.Y, floorY, ease(0, 0.5, u)), at.Z), flat(look).Unit)
		SenpuKit.begin(clone, floor)
		-- (down to a low bar already in the last steps: begun on the spot it was a hop of a stud, user 2026-12-29)
		local low = if r.load and frame then math.clamp((b.shoulder - 0.9 * k) - (frame.Y - floorY), 0, 0.62 * b.hip) else 0
		local down = low * ease(stop - 0.25, SLAMS[i] - 0.08, t) * (1 - ease(SLAMS[i] + 0.12, SLAMS[i] + 0.45, t))
		if fast > 0.03 then
			SenpuKit.run(b, floor, u * lengths[i] / (SenpuKit.StridePerCycle * k) + aside * 0.8, fast, false, down)
		else
			local heave = Tools.clamp01(1 - math.abs(t - SLAMS[i]) / 0.35)
			b:hips(V(0, -down - 0.10 * k * heave, -0.35 * k * heave), 10 * heave + 16 * clamp01(down / k), 0, 0)
			b:spine(V(-8 * heave - 10 * clamp01(down / k), 0, 0), V(4 + 10 * clamp01(down / k), 0, 0))
			b:stand(b.hipOut * 1.4, 0.7 * k * heave, 12)
		end
		if not slammed and r.load and #r.load.items > 0 then
			-- the plates in both arms, against the chest; then level with the sleeve, and home
			local reach = mix(1.35, 2.0, ease(SLAMS[i] - 0.13, SLAMS[i], t)) * k
			local high = mix(2.75 * k + 0.05 * k * math.sin(t * 22) * fast, if frame then frame.Y - floorY else 3, ease(stop - 0.30, SLAMS[i] - 0.13, t))
			local P = floor * V(0, high, -reach)
			SenpuKit.carry(r.load, P, floor.LookVector)
			SenpuKit.hands(clone, true, true)
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				b:hand(side, P + floor:VectorToWorldSpace(V(out * (r.load.radius * 0.80 + 0.12 * k), -r.load.radius * 0.42, 0.05 * k)), floor:VectorToWorldSpace(V(out, -0.55, 0.3)),
					floor:VectorToWorldSpace(V(-out * 0.15, 0.25, -1)).Unit, floor:VectorToWorldSpace(V(-out, 0.4, 0)).Unit, 1)
			end
			SceneFigure.face(clone.face, "calm", "grit", 0.9)
		else
			local bump = SenpuKit.during(BUMP - 0.35, BUMP, BUMP + 0.45, BUMP + 0.8, t)
			for _, side in ipairs({ "Left", "Right" }) do
				SenpuKit.hang(b, side, 0.35 * k * fast * (if side == "Left" then 1 else -1))
			end
			SenpuKit.hands(clone, true, bump < 0.3)
			if i ~= 2 and bump > 0 then
				-- (the two on the left: fist to fist)
				local meet = runners[1].rest:Lerp(runners[3].rest, 0.5) + UP * 3.9 * k - floor.LookVector * 0.28 * k
				local chest: CFrame = b:chest()
				local hung = chest * V(wide + 0.42 * k, -1.72 * k, -0.25 * k)
				b:hand("Right", hung:Lerp(meet, bump), floor:VectorToWorldSpace(V(1, -0.5, 0.2)), (-UP):Lerp(floor.LookVector, math.min(1, bump * 1.5)).Unit, floor:VectorToWorldSpace(V(-1, 0, 0)), 1)
				SceneFigure.face(clone.face, "calm", "joy", bump)
			elseif i == 2 and bump > 0 then
				local chest: CFrame = b:chest()
				b:hand("Right", (chest * V(wide + 0.42 * k, -1.72 * k, -0.25 * k)):Lerp(chest * V(wide + 0.35 * k, 1.5 * k, -0.5 * k), bump), floor:VectorToWorldSpace(V(1, -0.5, 0.2)),
					(-UP):Lerp(UP, bump * 0.9 + 0.05).Unit, floor:VectorToWorldSpace(V(-0.6, 0, -0.8)).Unit, 1)
				SceneFigure.face(clone.face, "calm", "joy", bump)
			elseif i == 3 and slammed and t < GOES + 0.4 then
				-- (too slow, and they know it: a hand behind the head)
				local sorry = SenpuKit.during(SLAMS[3] + 0.15, SLAMS[3] + 0.45, GOES + 0.05, GOES + 0.35, t)
				local top: CFrame = b:head()
				local chest: CFrame = b:chest()
				b:hand("Right", (chest * V(wide + 0.42 * k, -1.72 * k, -0.25 * k)):Lerp(top * V(0.45 * k, 0.55 * k, 0.85 * k + 0.07 * k * math.sin(t * 24)), sorry), top:VectorToWorldSpace(V(1, 0.5, 0)),
					(-UP):Lerp(top:VectorToWorldSpace(V(-0.7, 0.5, 0.2)).Unit, sorry).Unit, top:VectorToWorldSpace(V(-0.2, 0, -1)).Unit, 1)
				SceneFigure.face(clone.face, "worried", "joy", sorry * 0.6)
			else
				SceneFigure.face(clone.face, "calm", "grit", 0.4)
			end
		end
	end

	-- The lifter where they wait: the headband, and the three signs ----------------------------------------------
	local function poseSigns(t: number)
		local ready = ease(0, 0.3, t)
		body:hips(V(0, -0.10 * k * ready, 0), 3 * ready, 0, 0)
		body:stand(body.hipOut * mix(1.1, 1.5, ready), 0.3 * k, 12)
		local snap = 0
		for _, at in ipairs(SIGNS) do
			snap += math.exp(-((t - at) / 0.07) ^ 2)
		end
		body:spine(V(-3 - 3 * snap, 0, 0), V(mix(-16, 3, ease(TIED - 0.2, TIED + 0.1, t)) - 3 * snap, 0, 0))
		if t < TIED then
			SenpuKit.tie(body, arrive(0.42, 0.60, t) * (1 - 0.5 * ease(0.60, 0.72, t)) + 0.5 * arrive(0.72, 0.84, t), ease(0, 0.22, t))
			return
		end
		local chest: CFrame = body:chest()
		-- (each sign: where, fingers and palm of the left hand, then of the right)
		local signs = {
			{ V(-0.13, -0.05, -1.42), V(0.05, 1, -0.1), V(1, 0, 0), V(0.13, -0.05, -1.42), V(-0.05, 1, -0.1), V(-1, 0, 0) },
			{ V(-0.05, -0.30, -1.38), V(1, 0.05, -0.15), V(0, 1, 0), V(0.05, -0.08, -1.42), V(-1, 0.05, -0.15), V(0, -1, 0) },
			{ V(-0.10, 0.05, -1.30), V(0.05, 1, -0.05), V(0.4, 0, -1), V(0.12, 0.10, -1.62), V(-1, 0.12, 0), V(0, 0.1, 1) },
		}
		local now, was = 1, 1
		for i, at in ipairs(SIGNS) do
			if t >= at - 0.07 then
				now, was = i, math.max(1, i - 1)
			end
		end
		local u = ease(SIGNS[now] - 0.07, SIGNS[now] + 0.01, t)
		local a, b = signs[was], signs[now]
		local tight = 1 - 0.06 * snap
		for j, side in ipairs({ "Left", "Right" }) do
			local n = (j - 1) * 3
			local out = if side == "Right" then 1 else -1
			local place = (a[n + 1]:Lerp(b[n + 1], u)) * V(k, k, k * tight)
			local come = if now == 1 then ease(TIED, SIGNS[1], t) else 1
			body:hand(side, chest * place, chest:VectorToWorldSpace(V(out, -0.35, 0.1)), chest:VectorToWorldSpace(a[n + 2]:Lerp(b[n + 2], u)).Unit, chest:VectorToWorldSpace(a[n + 3]:Lerp(b[n + 3], u)).Unit, math.max(come, 0.05))
			body:shape(side, nil)
		end
		SceneFigure.face(face, "calm", "grit", ease(TIED, SIGNS[1], t))
	end

	-- The lifter on the platform --------------------------------------------------------------------------------
	local function poseDrop(t: number, floor: CFrame)
		local down = 1 - ease(STANDS, STOOD, t)
		local hit = math.exp(-math.max(0, t - LANDS) * 9) * (if t >= LANDS then 1 else 0)
		SenpuKit.kneel(body, floor, down * (if t < LANDS then mix(0.55, 1, ease(APPEARS, LANDS, t)) else 1), ease(LOOKS - 0.16, LOOKS + 0.06, t) * (if t > STANDS then down else 1), 0)
		body:shape("Right", if t < STOOD - 0.2 then "Fist" else nil)
		if t < LANDS then
			local u = clamp01((t - APPEARS) / (LANDS - APPEARS))
			SenpuKit.lift(body, 9.5 * k * (1 - u * u))
		elseif hit > 0.02 then
			SenpuKit.lift(body, -0.10 * k * hit)
		end
		-- (up again: a fist over the shoulder for the ones behind)
		local salute = SenpuKit.during(STOOD - 0.05, STOOD + 0.28, 8.95, 9.2, t)
		if salute > 0 then
			local chest: CFrame = body:chest()
			body:hand("Right", (chest * V(wide + 0.42 * k, -1.72 * k, -0.30 * k)):Lerp(chest * V(wide + 0.55 * k, 1.35 * k, -0.35 * k), salute), floor:VectorToWorldSpace(V(1, -0.5, 0.1)),
				(-UP):Lerp(UP, salute * 0.9 + 0.05).Unit, floor:VectorToWorldSpace(V(-0.5, 0, -0.85)).Unit, 1)
			body:shape("Right", "Fist")
		end
		SceneFigure.face(face, "calm", "grit", if t < STOOD then 1 else 0.5)
	end

	-- The camera of the lifter's own player ----------------------------------------------------------------------
	local eyeNow, aimNow = start.Position + UP * 5, start.Position
	local giveBack: ((number) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local out = spot.LookVector
	local across = spot.RightVector
	local side, reach, rise = 1, 3.6, 0
	local room = 1
	local lens = 46
	local signsRoom = 1
	local function wideShot(t: number): (Vector3, Vector3)
		local far = ease(CUT + 0.2, APPEARS - 0.1, t)
		local near = ease(LANDS + 0.1, 9.2, t)
		local eye = spot.Position + (out * mix(mix(2.0, 10.6 * k, far), math.min(8.4 / room, 10.6) * k, near) + across * side * mix(mix(1.0, reach, far), reach * 0.75, near)) * room + UP * (mix(mix(5.6, 3.0, far), 2.3, near) * k + rise * far)
		local bar = middle + UP * mix(3.0, 2.6, far)
		local lifter = spot.Position + UP * 3.3 * k
		return eye, bar:Lerp(lifter, 0.25 * far + 0.60 * ease(APPEARS - 0.5, LANDS + 0.2, t))
	end
	if own and rises then
		-- The signs: never from behind the wall in front of the place where they wait (State: the first moment was all wall;
		-- people don't count, they come and go).
		local eyeFirst, aimFirst = start * (V(2.1, 5.0, -7.4) * k), start * (V(0.1, 4.35, 0) * k)
		local walls = RaycastParams.new()
		walls.FilterType = Enum.RaycastFilterType.Exclude
		local skip: { Instance } = { figure, folder, crew.folder }
		for _ = 1, 6 do
			walls.FilterDescendantsInstances = skip
			local hit = Workspace:Raycast(aimFirst, (eyeFirst - aimFirst) * 1.15, walls)
			if hit == nil then
				break
			end
			local owner = hit.Instance:FindFirstAncestorWhichIsA("Model")
			if hit.Instance.Transparency < 0.9 and not (owner and owner:FindFirstChildWhichIsA("Humanoid")) and hit.Instance:FindFirstAncestorWhichIsA("Accessory") == nil then
				signsRoom = math.clamp((hit.Distance - 1) / (eyeFirst - aimFirst).Magnitude, 0.5, 1)
				break
			end
			table.insert(skip, hit.Instance)
		end
		-- (a wall, a judge or a sign in the way: from another side, or higher, and only then nearer. At the bench the judge in
		-- front left it four studs from their chest, Studio 2026-12-24)
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure, folder, crew.folder }
		local chest = spot.Position + UP * 4 * k
		local best = 0
		for _, try in ipairs({ { 3.6, 0 }, { 5.6, 0 }, { 1.6, 0 }, { 3.6, 2.4 }, { 7.4, 1.0 }, { 5.6, 3.6 } }) do
			for _, s in ipairs({ 1, -1 }) do
				local way = out * 11.6 * k + across * s * try[1] + UP * (try[2] - 0.8)
				-- (only what can be seen: the platform's invisible fence held it three studs from their chest at the bench)
				local hit = Workspace:Spherecast(chest, 1.4, way, params)
				for _ = 1, 8 do
					if hit == nil or hit.Instance.Transparency < 0.9 then
						break
					end
					params:AddToFilter(hit.Instance)
					hit = Workspace:Spherecast(chest, 1.4, way, params)
				end
				local clear = if hit then math.clamp(hit.Distance / way.Magnitude - 0.08, 0.35, 1) else 1
				if clear > best + 0.05 then
					best, side, reach, rise = clear, s, try[1], try[2]
				end
			end
		end
		room = best
	end
	local crown: number? = nil
	local function film(t: number)
		if t < CUT then
			local n = ease(0, CUT, t)
			aimNow = start * (V(0.1, 4.35, 0) * k)
			eyeNow = aimNow:Lerp(start * (V(2.1, 5.0, -7.4) * k), signsRoom):Lerp(aimNow:Lerp(start * (V(1.0, 4.8, -6.0) * k), math.min(1, signsRoom * 1.12)), n)
			lens = 44 + 14 * (1 - signsRoom)
			-- (a heavy lifter's bigger head: the headband was cut off by the black bar at 120 kg, State 2026-12-25. The lens
			-- opens until the hair fits, under the bar: 0.80 of the picture's half is seen)
			local top = crown
			if top == nil and head then
				top = head.Position.Y + head.Size.Y / 2 + 0.35 * k
				crown = top
			end
			if top then
				local away = flat(eyeNow - aimNow).Magnitude
				local half = math.atan((eyeNow.Y - aimNow.Y) / away) + math.atan((top - eyeNow.Y) / away)
				lens = math.clamp(2 * math.deg(math.atan(math.tan(math.max(half, 0.01)) / 0.80)), lens, 66)
			end
		else
			eyeNow, aimNow = wideShot(t)
			-- (the bench: the State backdrop hangs ten studs in front of them, so the lens opens instead)
			lens = 54 + 36 * (1 - room)
		end
	end

	-- The two puffs into the set-up -------------------------------------------------------------------------------
	type Step = { off: number, on: number, bar: boolean }
	local steps: { Step }? = nil
	local function stepsOf(): { Step }
		local said = figure:GetAttribute("ActedSteps")
		local lift = if typeof(said) == "string" then said else "Squat"
		local list: { Step }, at = {}, 0
		for i, part in ipairs(StationAnimationConfig.QuickSetups.PuffIn[lift]) do
			table.insert(list, { off = at, on = at + StationAnimationConfig.QuickGapSeconds, bar = i > 1 and part.from > StationAnimationConfig.Setups[lift].barHeldAt })
			at += StationAnimationConfig.QuickGapSeconds + part.seconds
		end
		return list
	end

	local scene: any = nil
	local heldAt: number? = nil -- (Studio only)
	local barThere = frame ~= nil
	local function step(t: number, dt: number, real: number)
		local base: CFrame = body:floor()
		local at = figure:GetAttribute("ActedArrived")
		local tau = if typeof(at) == "number" then math.max(Workspace:GetServerTimeNow() - at, 0) else nil
		local held = Workspace:GetAttribute("ActedHold")
		if tau and typeof(held) == "number" and RunService:IsStudio() then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end
		tails(t, 0.25 + 0.75 * ease(LANDS - 0.4, LANDS, t) * (1 - ease(STOOD, 9, t)))

		-- The copies ------------------------------------------------------------------------------------------
		if barThere then
			for i, when in ipairs(PUFFS) do
				once("puff" .. i, t >= when and crew.clones[i] ~= nil, function()
					local clone = crew.clones[i]
					local one = spotters[i]
					local here = runners[i].from
					if one and one:IsDescendantOf(Workspace) then
						SenpuKit.takeOver(crew, i, one, 0.7)
					else
						SenpuKit.show(clone, CFrame.lookAlong(here, runners[i].look), 0.7)
					end
					SceneCamera.shake(0.45, 0.35, here)
				end)
				once("slam" .. i, t >= SLAMS[i], function()
					local load = loads[i]
					if load then
						SenpuKit.slam(load)
						local where = middle + along * load.middle
						dust(where, if i == 3 then 8 else 18)
						SceneCamera.shake(if i == 3 then 0.55 else 1.0, 0.5, where)
					end
				end)
			end
			if tau == nil then
				for i = 1, 3 do
					poseRunner(i, t)
				end
			end
		end

		-- The lifter -------------------------------------------------------------------------------------------
		if tau == nil and not rises then
			body:turn("Neck", -4 * ease(0, 0.5, t), 0, 0)
			return
		end
		if tau == nil then
			local moved = flat(base.Position - start.Position).Magnitude > 1.5 or (typeof(held) == "number" and t > GOES + 0.15)
			if own and giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lens
				end)
			end
			film(t)
			for i, when in ipairs(SIGNS) do
				once("sign" .. i, t >= when, function()
					SceneCamera.shake(0.28, 0.2, base.Position)
				end)
			end
			once("goes", t >= GOES, function()
				Puff.burst(start.Position + UP * 3 * k, 7.5 * k, 0.7)
			end)
			if t < GOES then
				poseSigns(t)
			elseif t < APPEARS or not moved then
				hider.hide(false)
			else
				once("appears", true, function()
					Puff.burst(base.Position + UP * 11.5 * k, 8 * k, 0.8)
				end)
				hider.unhide()
				poseDrop(t, base)
				once("lands", t >= LANDS, function()
					dust(base.Position, 60)
					SceneCamera.shake(1.6, 0.8, base.Position)
				end)
				once("looks", t >= LOOKS, function()
					SceneCamera.shake(0.5, 0.35, base.Position)
				end)
			end
			return
		end

		-- Under the bar -----------------------------------------------------------------------------------------
		scene.over = true
		once("handover", true, function()
			SenpuKit.spot(crew)
		end)
		steps = steps or stepsOf()
		local gone, withBar = false, false
		for i, one in ipairs(steps :: { Step }) do
			if tau >= one.off + 0.04 and tau < one.on then
				gone, withBar = true, one.bar
			end
			once("off" .. i, tau >= one.off + 0.02, function()
				Puff.burst(base.Position + UP * 3 * k, (if one.bar then 10 else 7.5) * k, 0.7)
				if i == 1 then
					if giveBack then
						giveBack(0.01)
					end
					if screensBack then
						screensBack()
						screensBack = nil
					end
				end
			end)
			once("on" .. i, tau >= one.on - 0.02, function()
				local hips = figure:FindFirstChild("LowerTorso")
				local here = if hips and hips:IsA("BasePart") then hips.Position else base.Position + UP * 3 * k
				Puff.burst(here, (if one.bar then 10 else 7.5) * k, 0.5)
				SceneCamera.shake(if one.bar then 1.0 else 0.6, 0.45, here)
			end)
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
		SceneFigure.face(face, "calm", "grit", ease(0.3, 0.5, tau) * (1 - ease(1.7, 2.1, tau)))
	end

	local function view(_: number): (Vector3, Vector3)
		return eyeNow, aimNow
	end

	local function clean()
		hider.unhide()
		tailsRest()
		for _, load in ipairs(loads) do
			SenpuKit.slam(load)
		end
		if giveBack then
			giveBack(0.6)
		end
		if screensBack then
			screensBack()
		end
		-- (called off before the bar: the platform's own people are back)
		if crew.mode ~= "spot" then
			SenpuKit.dismiss(crew, 0.4)
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene = { step = step, view = view, clean = clean, over = not rises, fadeOut = 0.35 }
	return scene
end

SenpuWalk.ManyHands = ManyHands
SenpuWalk.barOf = barOf

return SenpuWalk
