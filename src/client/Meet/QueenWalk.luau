--!strict
--[[
	QueenWalk
	Client / Meet

	The walk out THROUGH THE FIRE of the Warrior Queen set (References/Brunhild Study.md: the old legend's queen lived behind a ring of
	fire, and four men could hardly carry her shield). ONE shot, no cut:

		the gate   where they waited, petals of flame shut round her; beside the platform a spark draws a ring of fire, and it opens
		the walk   she comes out of it, in no hurry, and turns to the hall
		the shield four men heave it out after her. It gets away from them, rolls at her back -
		the palm   - and she stops it dead with one hand and does not look round. Then she does
		the set-up (the server's attribute ActedArrived) flame shuts round her and opens at the bar; the shield is gone with it

	The server puts the body on the platform while it is out of sight (MeetEntrance.rise). Without it (Nationals, through its
	curtain) the ring opens behind her and she walks out of it alone.

	FireRack: the bar back in the rack in two blooms of flame.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local QueenKit = require(script.Parent:WaitForChild("QueenKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))
local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix

-- In seconds (EntranceConfig `rise`: moved at 0.4, 8.3 in all; art/scripts/make_queen_sound.py)
local DRAWN, OPENS, COMES, THERE = 0.85, 0.95, 1.25, 4.15
local SHIELD, LETGO, CLANG, LOOKS = 2.25, 5.30, 6.20, 6.85
local HEAVES, HEAVE = { 2.35, 3.05, 4.00, 4.75 }, 0.62
local TURNED = 4.75 -- (she faces the hall)

local QueenWalk = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

function QueenWalk.ThroughTheFire(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local own = figure == Players.LocalPlayer.Character
	local rises = figure:GetAttribute("ActedRise") == true
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	local bursts = ShadowKit.bursts(folder, k)
	local hider = ShadowKit.hider(figure)
	local gate = QueenKit.gate(context)
	local shield = WukongKit.thing(context, "QueenShield")
	local start: CFrame = context.base
	local said = figure:GetAttribute("ActedSpot")
	local spot: CFrame = if rises and typeof(said) == "CFrame" then said else start
	local floorY = spot.Y
	local scrapeAt = Tools.spot(folder, "Scrape", V(1.6, 0.1, 0.6) * k)
	local scrape = QueenKit.fire(scrapeAt, k * 0.55)
	local petalAt = Tools.spot(folder, "Petals", V(3, 5, 3) * k)
	local petals = QueenKit.petals(petalAt, k)

	-- Which way she turns to the hall (over the bar, or away from it) and which side the fire is on: where there is room for it
	-- all and for the camera. (At a Local meet a wall stands six studs behind where she comes on: she faces the crowd, over the
	-- bar, and on her own screen the rack is out of the picture for these seconds. Studio 2026-12-25.)
	local barAt = figure:GetAttribute("ActedBar")
	local rack, building = QueenKit.rackAt(if rises and typeof(barAt) == "CFrame" then barAt else nil)
	local seeThings: ((number, boolean?) -> ())? = nil -- (a chair, a sign: whatever stands where the gate opens)
	local side = 1
	local stage = spot
	local function at(x: number, up: number, out: number): Vector3
		return stage * V(-x * side * k, up * k, -out * k) -- (x toward the gate's side, out toward the hall)
	end
	local skip = { figure, folder, rack } :: { Instance } -- (what the camera may look through)
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(spot.Position, 26)) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		if model and model:FindFirstChildWhichIsA("Humanoid") and not table.find(skip, model) then
			table.insert(skip, model)
		end
	end
	local room = 1
	do
		local best = -1
		local bestSide, bestStage = side, stage
		for _, one in ipairs({ { 1, 0 }, { -1, 0 }, { 1, math.pi }, { -1, math.pi } }) do
			side, stage = one[1], spot * CFrame.Angles(0, one[2], 0)
			local eye, aim = at(-3.2, 4.0, 13), at(1.5, 3.4, 0)
			local clear = WukongKit.clear(aim, eye, skip)
			local score = clear + 0.7 * WukongKit.clear(eye, at(10.5, 4.4, -2), skip) + 0.3 * WukongKit.clear(at(0, 4, 0), at(12, 4, -1), skip)
			if score > best + 0.05 then
				best, room, bestSide, bestStage = score, clear, side, stage
			end
		end
		side, stage = bestSide, bestStage
	end

	-- Everything's places (studs at size 1, from the spot) -------------------------------------------------------------
	local EYE = V(-3.2, 4.0, 13)
	local G = V(10.5, 0, -2)
	local through = flat(at(EYE.X, 0, EYE.Z) - at(G.X, 0, G.Z)).Unit -- (out of the fire, at the camera: it hides what is behind it)
	-- (a wall close behind, as at the bench: everything a step toward the camera, or the ring of fire is cut off by it)
	do
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
		local out = stage.LookVector
		local wide = through:Cross(UP) * QueenKit.GateRadius * 1.4
		local short = 0
		for _, edge in ipairs({ at(G.X, 0, G.Z) + wide, at(G.X, 0, G.Z) - wide }) do
			local depth = -(edge - stage.Position):Dot(out) + 0.4 * k
			local from = edge + out * (depth + 0.5) + UP * 5 * k
			local hit = Workspace:Raycast(from, -out * (depth + 0.5), params)
			if hit then
				short = math.max(short, depth + 0.5 - hit.Distance)
			end
		end
		stage += out * math.min(short, 5 * k)
	end
	local gateSpot = at(G.X, QueenKit.GateRadius * 0.90, G.Z)
	local gateAt = CFrame.lookAlong(gateSpot, through)
	local gateFloor = V(gateSpot.X, floorY, gateSpot.Z)
	if own and building and typeof(barAt) == "CFrame" then
		seeThings = QueenKit.clearSpace({ { at = gateAt * CFrame.new(0, 0, -4 * k), size = V(11.5, 9, 14) * k },
			{ at = barAt, size = V(6, 8, 6) } }, building, { figure, folder })
	end
	local stands = at(-2.6, 0, 1.0)
	local hall = stage.LookVector
	-- her way: out of the fire, round to where she stops
	local corner = at(5.2, 0, 1.6)
	local WAY: { Vector3 } = {}
	for i = 0, 40 do
		local u = i / 40
		WAY[i + 1] = gateFloor:Lerp(corner, u):Lerp(corner:Lerp(stands, u), u)
	end
	local LONG: { number } = { 0 }
	for i = 2, #WAY do
		LONG[i] = LONG[i - 1] + (WAY[i] - WAY[i - 1]).Magnitude
	end
	local whole = LONG[#LONG]
	local function wayAt(d: number): (Vector3, Vector3)
		d = math.clamp(d, 0, whole)
		for i = 2, #WAY do
			if d <= LONG[i] then
				return WAY[i - 1]:Lerp(WAY[i], (d - LONG[i - 1]) / math.max(LONG[i] - LONG[i - 1], 1e-3)), (WAY[i] - WAY[i - 1]).Unit
			end
		end
		return WAY[#WAY], (WAY[#WAY] - WAY[#WAY - 1]).Unit
	end
	-- (steady, and slowing over the last step)
	local function goneAt(t: number): number
		local u = clamp01((t - COMES) / (THERE - COMES))
		local slow = 0.80
		local top = 1 / (slow + (1 - slow) / 2)
		return whole * (if u < slow then top * u else top * slow + top * (u - slow) - top * (u - slow) ^ 2 / (2 * (1 - slow)))
	end

	-- The shield: `middle` of it and the way its face looks --------------------------------------------------------------
	local big = k * 1.0
	local R = QueenKit.ShieldRadius * big
	local release, stopped = at(7.4, 0, 0.4), stands + (at(1, 0, 0) - at(0, 0, 0)).Unit * (R + 3.05 * k) - hall * 0.35 * k
	local across = flat(at(1, 0, 0) - at(0, 0, 0)).Unit -- (toward the gate's side)
	local function hauled(i: number): Vector3 -- (after `i` heaves)
		return gateFloor:Lerp(release, clamp01(0.10 + 0.90 * (i / #HEAVES)))
	end
	local function heavesDone(t: number): number
		local n = 0
		for _, one in ipairs(HEAVES) do
			n += ease(one, one + HEAVE, t)
		end
		return n
	end
	local function facingAt(n: number): Vector3
		return through:Lerp(hall, ease(0.8, 3.2, n)).Unit
	end
	local rolled = (release - stopped).Magnitude / R
	local function shieldAt(t: number): (CFrame, number)
		local n = heavesDone(t)
		local where, look = hauled(n), facingAt(n)
		local spin, tilt, grow = 0, 0, 1
		if t < LETGO then
			tilt = 3 * math.sin(t * 21) * (if n % 1 > 0.03 then 1 else 0)
			grow = mix(0.9, 1, ease(0, 0.6, n))
			if t < SHIELD then
				where = gateFloor - through * 1.8 * k
			else
				where = (gateFloor - through * 1.8 * k):Lerp(where, ease(SHIELD, SHIELD + 0.35, t))
			end
		else
			local u = clamp01((t - LETGO) / (CLANG - LETGO))
			local go = u * u * (1.6 - 0.6 * u)
			where, look = release:Lerp(stopped, go), hall
			spin = rolled * go
			local after = math.max(0, t - CLANG)
			tilt = 4 * math.sin(u * 9) * (if t < CLANG then 1 else 0) + 6 * math.exp(-after * 7) * math.sin(after * 38) * (if t >= CLANG then 1 else 0)
		end
		local r = R * grow
		-- (rolling toward her: over the top in the way it goes)
		local upright = CFrame.lookAlong(V(where.X, floorY, where.Z), look) * CFrame.Angles(math.rad(tilt), 0, 0) * CFrame.new(0, r, 0)
		local way = if upright.RightVector:Dot(-across) > 0 then -1 else 1
		return upright * CFrame.Angles(0, 0, way * spin), grow
	end

	-- The men ------------------------------------------------------------------------------------------------------------
	local men: { QueenKit.Bearer } = {}
	local menGo: (() -> ())? = nil
	if rises then
		men, menGo = QueenKit.bearers(folder, spot.Position, nil, 4)
	end
	-- two pull (at the side it goes to), two push; one of each in front of it, one behind
	type Post = { pulls: boolean, front: number, high: number }
	local POSTS: { Post } = { { pulls = true, front = 1, high = 0.30 }, { pulls = true, front = -1, high = 0.05 }, { pulls = false, front = 1, high = 0.05 }, { pulls = false, front = -1, high = 0.30 } }
	local function postFloor(post: Post, n: number, out: number): CFrame
		local where, look = hauled(n), facingAt(n)
		local right = look:Cross(UP)
		-- the side it is hauled to is `lead`
		local lead = if right:Dot(-across) > 0 then right else -right
		local tight = mix(0.55, 1, ease(0.3, 1.6, n))
		local x = (R + (if post.pulls then 1.55 else 1.35) * k) * tight * (if post.pulls then 1 else -1)
		local z = mix(if post.pulls then 1.7 else -1.7, 1.05 * post.front, ease(0.3, 1.6, n)) * k
		local spotAt = where + lead * (x + (if post.pulls then out else 0)) + look * z
		return CFrame.lookAlong(V(spotAt.X, floorY, spotAt.Z), if post.pulls then -lead else lead)
	end
	local function poseMan(i: number, man: QueenKit.Bearer, t: number)
		local post = POSTS[i]
		local b = man.body
		local mk: number = b.tall
		local n = heavesDone(math.min(t, LETGO))
		local floor = postFloor(post, n, 0)
		if t < SHIELD - 0.05 then
			QueenKit.place(man, CFrame.new(gateFloor - UP * 60 + V(i * 8, 0, 0)))
			return
		end
		if t < LETGO then
			local come = 1 - ease(SHIELD, SHIELD + 0.35, t)
			floor -= through * 3.0 * k * come
			QueenKit.place(man, floor)
			local strain = 0
			for _, one in ipairs(HEAVES) do
				strain = math.max(strain, SenpuKit.during(one - 0.12, one + 0.1, one + HEAVE - 0.1, one + HEAVE + 0.15, t))
			end
			local shake = 0.02 * math.sin(t * 47 + i * 2) * strain
			if post.pulls then
				b:hips(V(shake, -0.75 - 0.25 * strain, 0.75 + 0.35 * strain) * mk, -14 - 10 * strain, 0, 0)
				b:spine(V(2, 0, 4 * math.sin(t * 5 + i)), V(-6 + 20 * strain, 0, 0))
			else
				b:hips(V(shake, -0.70 - 0.25 * strain, -0.10 - 0.30 * strain) * mk, 30 + 12 * strain, 0, 0)
				b:spine(V(-4, 0, 4 * math.sin(t * 5 + i)), V(20 - 22 * strain, 0, 0))
			end
			-- (a foot stays where it is while the other goes: one in each half of a heave)
			for s, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local done, moving = 0, 0
				for _, one in ipairs(HEAVES) do
					local u = ease(one + (s - 1) * 0.28, one + (s - 1) * 0.28 + 0.32, t)
					done += u
					moving = math.max(moving, math.sin(math.pi * u))
				end
				local own0 = postFloor(post, done, 0) - through * 3.0 * k * come
				local z = if post.pulls then -0.35 + 0.55 * o else 0.75 + 0.75 * o
				b:foot(which, own0 * V(o * b.hipOut * 1.35, 0, z * mk), 0.22 * moving * mk, 14, if post.pulls then 0 else 26)
			end
			local disc, grow = shieldAt(t)
			local center, look = disc.Position, disc.LookVector
			local lead = -floor.LookVector * (if post.pulls then 1 else -1)
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local a = post.high + (if o > 0 then 0.13 else -0.13) - 0.10
				local rim = center + lead * (if post.pulls then 1 else -1) * math.cos(a) * R * grow * 0.985 + UP * math.sin(a) * R * grow + look * 0.30 * post.front * k
				local chest: CFrame = b:chest()
				local fingers = if post.pulls then (rim - chest.Position).Unit else (UP * 0.8 + floor.LookVector * 0.6).Unit
				local palm = if post.pulls then (-look * post.front) else floor.LookVector
				b:hand(which, rim - (if post.pulls then lead * -0.12 * k else floor.LookVector * 0.30 * k), chest:VectorToWorldSpace(V(o, -0.6, 0.3)), fingers, palm - fingers * palm:Dot(fingers), 1)
				b:shape(which, if post.pulls then "Fist" else nil)
			end
			SceneFigure.face(man.face, "grit", "scream", strain)
			return
		end
		-- it has got away from them
		local a = t - LETGO
		for _, which in ipairs({ "Left", "Right" }) do
			b:shape(which, nil)
		end
		if post.pulls and post.front < 0 then
			-- round behind it, arms going, and there he stays with both hands on his head
			local away = floor.Position:Lerp(at(5.0, 0, -2.2), ease(0, 0.45, a)):Lerp(V(stopped.X, floorY, stopped.Z) + across * (R + 1.5 * k) - hall * 1.2 * k, ease(0.25, 1.0, a))
			local herWay = flat(stands - away).Unit
			local look = floor.LookVector:Lerp(herWay, ease(0.45, 1.1, a))
			QueenKit.place(man, CFrame.lookAlong(away, if look.Magnitude > 0.05 then look.Unit else herWay))
			local here: CFrame = b:floor()
			local off = SenpuKit.during(0, 0.18, 0.55, 0.95, a)
			b:hips(V(0, -0.25 * off, 0.25 * off) * mk, -16 * off, 0, 10 * post.front * off)
			b:spine(V(4, 0, 0), V(6 * off + 4, 0, 0))
			local run = clamp01(a / 0.70) * 2
			for s, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local p = (run + s * 0.5) % 1
				b:foot(which, here * V(o * b.hipOut * 1.3, 0, 0.5 * math.sin(p * math.pi * 2) * off * mk), math.max(0, math.cos(p * math.pi * 2)) * 0.5 * off * mk, 12, 0)
			end
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local chest: CFrame = b:chest()
				local turn = a * 13 * o
				local wild = chest * V(o * (b.shoulderOut + 1.2 * mk), (0.4 + 0.9 * math.sin(turn)) * mk, -0.9 * math.cos(turn) * mk)
				local topOf: CFrame = b:head()
				-- (both hands go to the head as it hits her palm)
				local awe = ease(CLANG + 0.10, CLANG + 0.45, t)
				local onHead = topOf * V(o * 0.78 * mk, 0.38 * mk, -0.05 * mk)
				local hung = chest * V(o * (b.shoulderOut + 0.42 * mk), -1.72 * mk, -0.25 * mk)
				b:hand(which, hung:Lerp(wild, off):Lerp(onHead, awe), chest:VectorToWorldSpace(V(o, -0.2 + awe * 0.6, 0.3)), (-UP):Lerp(chest:VectorToWorldSpace(V(o * 0.7, 0.6, -0.2)), off):Lerp(chest:VectorToWorldSpace(V(-o * 0.5, 0.85, 0.1)), awe).Unit,
					chest:VectorToWorldSpace(V(-o, 0.02, 0.02)).Unit, 1)
			end
			SceneFigure.face(man.face, "scream", "scream", 1)
		else
			-- flat on his face: the two who pushed where they stood, the one in its way with a dive toward the hall
			local down = ease(0.05, 0.52, a)
			local here = floor + floor.LookVector * 0.6 * k * down
			if post.pulls then
				local leap = ease(0, 0.5, a)
				here = CFrame.lookAlong(floor.Position + (hall * 2.3 + across * 0.4) * k * leap, floor.LookVector:Lerp((hall + across * 0.7).Unit, ease(0, 0.3, a)).Unit) + UP * 1.0 * k * math.sin(math.pi * leap)
			end
			QueenKit.place(man, here)
			local up = ease(CLANG + 0.15, CLANG + 0.55, t)
			b:hips(V(0, 0, 0), 0, 0, 0)
			b:spine(V(4 * down + 8 * up, 0, 0), V(20 * down + 34 * up, 0, 0))
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				b:foot(which, here * V(o * b.hipOut * 1.4, 0, 0.1 * o), 0, 16, 40 * down)
				local chest: CFrame = b:chest()
				b:hand(which, chest * V(o * (b.shoulderOut + mix(0.2, 0.75, down) * mk), mix(0, 1.35, down) * mk, mix(-1.7, -0.45, down) * mk), chest:VectorToWorldSpace(V(o, 0, 0.3)),
					chest:VectorToWorldSpace(V(o * 0.15, 1, -0.05)).Unit, chest:VectorToWorldSpace(V(0, 0.05, -1)).Unit, 1)
			end
			QueenKit.fall(man, here, down)
			if down >= 1 then
				once("flat" .. i, true, function()
					dust(here.Position + here.LookVector * 2 * k, 24)
					SceneCamera.shake(0.5, 0.3, here.Position)
				end)
			end
			SceneFigure.face(man.face, "scream", "grit", SenpuKit.during(0.45, 0.55, 0.9, 1.2, a))
		end
	end

	-- She -----------------------------------------------------------------------------------------------------------------
	local herNow = stands
	local function poseHer(t: number, base: CFrame)
		local gone = goneAt(t)
		local here, way = wayAt(gone)
		herNow = here
		local walks = 1 - ease(THERE - 0.35, THERE + 0.10, t)
		local turn = ease(THERE - 0.45, TURNED, t)
		local look = way:Lerp(hall, turn)
		QueenKit.walk(body, base, gone / k, walks)
		-- (the turn on the spot: one foot, then the other)
		if walks <= 0.02 and t < TURNED + 0.1 then
			for s, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local lift = math.sin(math.pi * clamp01((t - THERE - 0.08 - (s - 1) * 0.25) / 0.28))
				body:foot(which, base * V(o * body.hipOut * 1.15, 0, -0.12 * o * k), 0.18 * k * lift, 12, 16 * lift)
			end
		end
		-- which of her hands is on the shield's side, once she faces the hall
		local near = if CFrame.lookAlong(V(0, 0, 0), hall).RightVector:Dot(across) > 0 then "Right" else "Left"
		local far = if near == "Right" then "Left" else "Right"
		local catch = ease(CLANG - 0.42, CLANG - 0.06, t)
		local hit = math.exp(-math.max(0, t - CLANG) * 9) * (if t >= CLANG then 1 else 0)
		local glance = ease(LOOKS, LOOKS + 0.40, t) * (1 - ease(LOOKS + 0.95, LOOKS + 1.35, t))
		local toShield = if near == "Right" then -1 else 1 -- (a turn to her left is +)
		if walks < 1 then
			local still = 1 - walks
			body.joints.Waist.Transform *= CFrame.Angles(0, math.rad((6 * catch + 8 * glance) * toShield) * still, math.rad(2.5 * toShield * hit))
			body.joints.Neck.Transform *= CFrame.Angles(math.rad((5 * (1 - glance) - 3 * glance) * still), math.rad(62 * glance * toShield), 0)
		end
		local chest: CFrame = body:chest()
		local phase = gone / k / QueenKit.Stride * math.pi * 2
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local swing = math.cos(phase) * (if which == "Right" then 1 else -1) * walks
			-- (long easy arms, the hands a little out from the skirt)
			local hung = chest * V(o * (body.shoulderOut + 0.62 * k), (-1.62 + 0.10 * math.abs(swing)) * k, (-0.15 - 0.80 * swing) * k)
			local p, f, palm = hung, chest:VectorToWorldSpace(V(o * 0.30, -0.95, -0.22 * swing - 0.05)).Unit, chest:VectorToWorldSpace(V(-o, -0.25, 0.1)).Unit
			local elbow = chest:VectorToWorldSpace(V(o * 0.9, 0, 0.6))
			if which == far then
				-- on her hip
				local on = ease(TURNED - 0.35, TURNED + 0.25, t)
				local hip = body.root.CFrame * (body.joints.Root.Attachment0 :: Attachment).CFrame * body.joints.Root.Transform * V(o * (body.hipOut + 0.72 * k), 0.38 * k, -0.18 * k)
				p, f, palm = p:Lerp(hip, on), f:Lerp(chest:VectorToWorldSpace(V(-o * 0.35, -0.55, -0.75)), on).Unit, palm:Lerp(chest:VectorToWorldSpace(V(-o, 0, 0.1)), on).Unit
				elbow = elbow:Lerp(chest:VectorToWorldSpace(V(o, -0.1, 0.75)), on)
			elseif catch > 0 then
				-- straight out to the side: the rim runs into her palm (where it is in her own space, before she is moved)
				local goal = CFrame.lookAlong(here, look.Unit)
				local disc = shieldAt(math.max(t, CLANG))
				local high = math.clamp((chest.Position.Y - base.Y) + 0.55 * k - R, -0.5 * R, 0.5 * R) * 0.6
				-- (the edge at that height: the shield is round, so it lies further in than at the middle)
				local rim = disc.Position - across * (math.sqrt(R * R - high * high) - 0.03 * k) + UP * high
				local mine = base * goal:PointToObjectSpace(rim)
				p = p:Lerp(mine, catch)
				f, palm = f:Lerp(chest:VectorToWorldSpace(V(o * 0.12, 1, -0.05)), catch).Unit, palm:Lerp(chest:VectorToWorldSpace(V(o, 0, 0)), catch).Unit
				elbow = elbow:Lerp(chest:VectorToWorldSpace(V(o * 0.2, -1, 0.2)), catch)
			end
			palm = (palm - f * palm:Dot(f))
			body:hand(which, p, elbow, f, if palm.Magnitude > 0.05 then palm.Unit else chest.LookVector, 1)
			body:shape(which, nil)
		end
		SceneFigure.face(face, "calm", "joy", 0.35 * ease(LOOKS + 1.0, LOOKS + 1.5, t))
		WukongKit.move(body, base, CFrame.lookAlong(V(here.X, base.Y, here.Z), look.Unit))

	end

	-- The camera of the lifter's own player: one shot ------------------------------------------------------------------------
	local eyeNow, aimNow, lens = at(EYE.X, EYE.Y, EYE.Z), stands + UP * 4 * k, 58
	local giveBack: ((number) -> ())? = nil
	local cut = false -- (her own screen went straight to the bar)
	local screensBack: (() -> ())? = nil
	local EYES = { { 0, V(-0.4, 3.6, 10.2) }, { 1.3, V(-1.0, 3.6, 10.8) }, { 4.3, EYE }, { 6.2, V(-3.0, 3.9, 12.6) }, { 8.6, V(-2.4, 3.8, 11.0) } }
	local AIMS = { { 0, V(9.6, 4.0, -2.4) }, { 1.3, V(8.6, 3.9, -1.8) }, { 4.3, V(2.9, 3.5, 0.3) }, { 5.6, V(2.4, 3.4, 0.3) }, { 8.6, V(0.6, 3.6, 0.6) } }
	local function film(t: number)
		local e, a = Tools.path(EYES, t), Tools.path(AIMS, t)
		aimNow = at(a.X, a.Y, a.Z)
		local eye = at(e.X, e.Y, e.Z)
		local centre = at(1.5, 3.4, 0)
		eyeNow = centre:Lerp(eye, room)
		lens = mix(60, 56, ease(5.5, 8.4, t)) + 24 * (1 - room)
	end

	-- The blooms into the set-up ----------------------------------------------------------------------------------------------
	type Step = { off: number, on: number, bar: boolean }
	local steps: { Step }? = nil
	local function stepsOf(): { Step }
		local lift = tostring(figure:GetAttribute("ActedSteps") or "Squat")
		local list: { Step }, from = {}, 0
		for i, part in ipairs(StationAnimationConfig.QuickSetups.FireIn[lift]) do
			table.insert(list, { off = from, on = from + StationAnimationConfig.QuickGapSeconds, bar = i > 1 and part.from > StationAnimationConfig.Setups[lift].barHeldAt })
			from += StationAnimationConfig.QuickGapSeconds + part.seconds
		end
		return list
	end

	local scene: any = nil
	local heldAt: number? = nil -- (Studio only)
	local GONE = CFrame.new(0, -200, 0)
	local function step(t: number, dt: number, real: number)
		local base: CFrame = body:floor()
		local arrived = figure:GetAttribute("ActedArrived")
		local tau = if typeof(arrived) == "number" then math.max(Workspace:GetServerTimeNow() - arrived, 0) else nil
		local held = Workspace:GetAttribute("ActedHold")
		if tau and typeof(held) == "number" and RunService:IsStudio() then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end
		if not rises then
			-- (walking out through a curtain: the ring opens behind her, and she comes out of it)
			if tau == nil then
				local behind = CFrame.lookAlong(start.Position - start.LookVector * 1.6 * k + UP * QueenKit.GateRadius * 0.9 * k, start.LookVector)
				local shut = 1 - ease(1.9, 2.4, t)
				gate(behind, t, clamp01((t - 0.05) / 0.55) * shut, Tools.spring(0.55, 0.85, t) * (if t > 0.55 then 1 else 0) * shut)
				return
			end
		elseif tau == nil then
			local moved = flat(base.Position - start.Position).Magnitude > 1.5 or (typeof(held) == "number" and t > 0.6)
			if own and giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lens
				end)
			end
			if seeThings then
				seeThings(0)
			end
			once("shut", true, function()
				QueenKit.bloom(start, k, false, 0.5)
			end)
			if t < COMES or not moved then
				-- (gone from where they wait the moment the petals have shut)
				if t > 0.16 then
					hider.hide(false)
				end
			else
				hider.unhide()
				poseHer(t, base)
			end
			local shut = 1 - ease(4.45, 5.0, t)
			gate(gateAt, t, clamp01((t - 0.12) / (DRAWN - 0.12)) * shut, (if t > OPENS then Tools.spring(OPENS, OPENS + 0.34, t) else 0) * shut)
			once("open", t >= OPENS, function()
				petalAt.CFrame = gateAt * CFrame.new(0, 0, -1.5 * k)
				petals:Emit(34)
				SceneCamera.shake(1.0, 0.6, gateFloor)
			end)
			if t >= SHIELD then
				local disc, grow = shieldAt(t)
				shield(disc, V(1, 1, 1) * big * grow, 1)
				local pulling = 0
				for _, one in ipairs(HEAVES) do
					pulling = math.max(pulling, SenpuKit.during(one, one + 0.1, one + HEAVE - 0.15, one + HEAVE, t))
				end
				scrapeAt.CFrame = CFrame.new(disc.Position.X, floorY + 0.1, disc.Position.Z)
				Tools.steady(scrape, if t < LETGO then 70 * pulling else 0)
				for i, one in ipairs(HEAVES) do
					once("heave" .. i, t >= one + 0.05, function()
						dust(V(disc.Position.X, floorY, disc.Position.Z), 14)
						SceneCamera.shake(0.35, 0.3, disc.Position)
					end)
				end
				once("clang", t >= CLANG, function()
					dust(V(disc.Position.X, floorY, disc.Position.Z), 60)
					bursts.splash(disc.Position - across * R, 30)
					SceneCamera.shake(2.0, 0.7, disc.Position)
				end)
			end
			for i, man in ipairs(men) do
				poseMan(i, man, t)
			end
			film(t)
			return
		end

		-- Under the bar -------------------------------------------------------------------------------------------------------
		scene.over = true
		if seeThings then
			seeThings(1, true)
		end
		steps = steps or stepsOf()
		local gone, withBar = false, false
		if rises then
			gate(gateAt, t, 0, 0)
		else
			gate(GONE, t, 0, 0)
		end
		local now = tau :: number
		for i, one in ipairs(steps :: { Step }) do
			-- (on her own screen the picture cuts to the bar right here: nothing stays behind where she stood, least of all flames in front of
			-- the new camera. Everyone else sees the petals shut round her)
			cut = cut or (i == 1 and now >= one.off and giveBack ~= nil)
			if now >= one.off + (if cut and i == 1 then 0 else 0.10) and now < one.on then
				gone, withBar = true, one.bar
			end
			local hips = figure:FindFirstChild("LowerTorso")
			local here = if hips and hips:IsA("BasePart") then hips.Position else base.Position + UP * 3 * k
			local floor = CFrame.new(V(here.X, base.Y, here.Z)) * base.Rotation
			once("off" .. i, now >= one.off, function()
				if not (cut and i == 1) then
					QueenKit.bloom(floor, k, false, if i == 1 then 0 else 0.6, if one.bar then 1.25 else 1)
				end
				if i == 1 then
					if rises and not cut then
						QueenKit.bloom(CFrame.new(stopped), k, false, 0, 1.3)
					end
					if giveBack then
						giveBack(0.01)
					end
					if screensBack then
						screensBack()
						screensBack = nil
					end
				end
			end)
			once("on" .. i, now >= one.on - 0.02, function()
				QueenKit.bloom(floor, k, true, 0, if one.bar then 1.25 else 1)
				dust(floor.Position, 18)
				SceneCamera.shake(if one.bar then 1.1 else 0.7, 0.5, here)
			end)
		end
		once("carried", cut or now >= 0.12, function()
			shield(GONE, Vector3.one, 0)
			if menGo then
				menGo()
			end
		end)
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end

	local function clean()
		hider.unhide()
		if seeThings then
			seeThings(1)
		end
		if menGo then
			menGo()
		end
		if giveBack then
			giveBack(0.6)
		end
		if screensBack then
			screensBack()
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene = { step = step, view = function()
		return eyeNow, aimNow
	end, clean = clean, over = not rises, fadeOut = 0.35 }
	return scene
end

-- The bar back in the rack, and out from under it (StationAnimationConfig.QuickReracks): their own animation goes on underneath.
function QueenWalk.FireRack(context: any): any
	local body, figure = context.body, context.figure
	local k: number = context.size
	local way = StationAnimationConfig.QuickReracks.FireIn[tostring(figure:GetAttribute("ActedRack"))]
	local steps = if way then way.steps else {}
	local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
	local hider = ShadowKit.hider(figure)
	local once = SenpuKit.onces()
	local function step(t: number, _: number, _: number)
		local base: CFrame = body:floor()
		local here = if hips then hips.Position else base.Position + UP * 3 * k
		local floor = CFrame.new(V(here.X, base.Y, here.Z)) * base.Rotation
		local gone, withBar = false, false
		for i, one in ipairs(steps) do
			local on = one.off + StationAnimationConfig.QuickGapSeconds
			if t >= one.off + 0.10 and t < on then
				gone, withBar = true, one.bar == true
			end
			once("off" .. i, t >= one.off, function()
				QueenKit.bloom(floor, k, false, 0.6, if one.bar then 1.25 else 1)
			end)
			once("on" .. i, t >= on, function()
				QueenKit.bloom(floor, k, true, 0, if one.bar then 1.25 else 1)
				SceneCamera.shake(if one.bar then 0.9 else 0.5, 0.5, here)
			end)
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
	end
	return { step = step, view = function()
		return body:floor().Position + UP * 5, body:floor().Position
	end, clean = hider.unhide, over = true, fadeOut = 0.1 }
end

return QueenWalk
