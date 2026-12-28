--!strict
--[[
	QueenMoves
	Client / Meet

	The celebration THE QUEEN'S STONE of the Warrior Queen set (References/Brunhild Study.md: in the old legend she throws a stone
	that a crowd of men can hardly carry; four spotters here, user 2026-12-25). ONE shot, no cut:

		the men    the four who dragged her shield stagger in with it
		she        takes it off them with one hand, up over her head, and tosses it as high as the hall allows
		the catch  on the same hand: the floor breaks, the men are thrown off their feet
		the shout  one, the stone still over her head
		back       she lets it go to them, and it takes all four to their haunches; how they get it out: Meet/QueenCarry

	PERFORMANCE: QueenKit (four men) and one stone of 2,200 triangles, for six seconds.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local QueenCarry = require(script.Parent:WaitForChild("QueenCarry"))
local QueenKit = require(script.Parent:WaitForChild("QueenKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local during = SenpuKit.during

-- FEW THINGS, EACH WITH TIME TO FLOW INTO THE NEXT (user 2026-12-25: "too choppy not smooth"): the men carry, reel back, look up,
-- duck, stare, and catch it; no more than that.
-- In seconds (5.8 in all: CelebrationConfig TheQueensStone; art/scripts/make_queen_sound.py)
local STOPS, TAKES, LOADED, TOSS, CATCH, STANDS, SHOUT, HUSH, GIVES, LANDS = 1.20, 1.30, 2.02, 2.28, 3.30, 3.84, 3.80, 4.40, 4.50, 5.06
local SECONDS = 5.8
local RADIUS, REST = 2.5, 0.90 -- (art/scripts/build_queen_stone_01.py: its flat underside lies at 0.90 of it)

local QueenMoves = {}

-- How long an arm is, shoulder joint to the middle of the hand.
local function armOf(body: any): number
	local j = body.joints
	local function between(a: Attachment, b: Attachment): number
		return (a.Position - b.Position).Magnitude
	end
	return between(j.RightElbow.Attachment0, j.RightShoulder.Attachment1) + between(j.RightWrist.Attachment0, j.RightElbow.Attachment1)
		+ (j.RightWrist.Attachment1 :: Attachment).Position.Magnitude
end

local function TheQueensStone(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local head0 = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local dust, bursts = SenpuKit.dust(folder, k), ShadowKit.bursts(folder, k)
	local cracks = ShadowKit.cracks(folder, k * 1.4, 7, Color3.fromRGB(255, 96, 112))
	local stone = WukongKit.thing(context, "QueenStone")
	local petalAt = Tools.spot(folder, "Petals", V(3, 1, 3) * k)
	local petals = QueenKit.petals(petalAt, k)
	local rackLink = figure:FindFirstChild("MeetRack")
	local rack = if rackLink and rackLink:IsA("ObjectValue") then rackLink.Value else nil
	local men, menGo, handBack = QueenKit.bearers(folder, base.Position, rack, 4)

	-- Which side they come from: where there is room, and where the camera sees them
	local EYE, AIM = V(-1.4, 3.0, 12.6), V(1.9, 4.6, 0)
	local side, room = 1, 1
	local function at(p: Vector3): Vector3
		return base * V(p.X * side * k, p.Y * k, -p.Z * k) -- (x toward the men's side, z out in front of her)
	end
	local BRING, THEIRS, CARRIED = 4.4, 3.35, 2.1 -- (where they stop with it, how high they have it, how far they come)
	local deep = 0 -- (how far in front of her they stop: more where someone stands close behind)
	-- round the back of it, their faces to the camera and nobody between it and her
	local POSTS = { { x = 2.60, z = 1.10 }, { x = 2.35, z = -1.60 }, { x = 0.05, z = -2.85 }, { x = -2.10, z = -1.95 } }
	do
		local skip = { figure, folder } :: { Instance }
		if rack then
			table.insert(skip, rack)
		end
		local spotters = SenpuKit.spottersNear(base.Position, 45, rack) :: { any }
		table.insert(spotters, figure)
		local peopleRoom = SceneCamera.people(spotters)
		local best, bestSide, bestDeep = -math.huge, side, deep
		for _, one in ipairs({ 1, -1 }) do
			side = one
			local clear = WukongKit.clear(at(AIM), at(EYE), skip)
			local way = WukongKit.clear(at(V(1, 4, 0)), at(V(8.5, 4, 0)), skip)
			for _, z in ipairs({ 0, 0.8, 1.6, 2.4 }) do
				local free = 0 -- (nobody stands where one of them goes: the coach by the back wall, a judge)
				for _, post in ipairs(POSTS) do
					for _, x in ipairs({ BRING, BRING + CARRIED }) do
						free += math.min(peopleRoom(at(V(x + post.x, 0, z + post.z))) - 1.5, 0)
					end
				end
				local score = clear + 0.8 * way + 0.6 * free - 0.08 * z
				if score > best + 0.03 then
					best, room, bestSide, bestDeep = score, clear, one, z
				end
			end
		end
		side, deep = bestSide, bestDeep
	end
	local near = if side > 0 then "Right" else "Left"
	local far = if near == "Right" then "Left" else "Right"

	-- Her hand over her head, and how high the stone may go under this roof
	local R = RADIUS
	local top = (body.shoulder + armOf(body) * 0.95) / k
	local held = top + R * REST + 0.10
	local flight = 4.6
	do
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure, folder }
		local roof = Workspace:Raycast(at(V(1.2, 7, 0)), UP * 40, params)
		if roof then
			flight = math.clamp((roof.Position.Y - base.Y) / k - held - R - 0.6, 1.2, flight)
		end
	end

	-- The stone ------------------------------------------------------------------------------------------------------------
	local function broughtAt(t: number): number -- (how far they have come: hurried, and dead slow at the end)
		local u = clamp01(t / STOPS)
		return CARRIED * (u * (1.5 - 0.5 * u * u))
	end
	local HOLD_X = 1.30
	local TAKE = { { TAKES, V(BRING, THEIRS, deep) }, { 1.58, V(3.95, 5.2, deep * 0.75) }, { 1.80, V(2.75, 7.4, deep * 0.3) }, { LOADED, V(HOLD_X, held - 1.10, 0) } }
	local ENDS = 4.35 -- (how high they still have it, down on their haunches)
	local CAUGHT = 7.4
	-- 0..1, how far the weight has her down: in at the speed it falls with, and slowly up again
	local function gives(t: number): number
		local a = t - CATCH
		if a <= 0 or t >= STANDS then
			return 0
		end
		local low = 0.20
		if a < low then
			return 1 - (1 - a / low) ^ 2.2
		end
		return 1 - ease(CATCH + low, STANDS, t)
	end
	local function stoneAt(t: number): (Vector3, CFrame)
		if t < TAKES then
			local gone = broughtAt(t)
			local still = 1 - ease(STOPS - 0.45, TAKES - 0.05, t) -- (steady by the time she has it)
			local sway = math.sin(gone * 5.5) * still
			return V(BRING + CARRIED - gone, THEIRS + 0.10 * math.abs(sway), deep + 0.10 * sway), CFrame.Angles(math.rad(3 * sway), 0, math.rad(3 * math.cos(gone * 4) * still))
		elseif t < LOADED then
			return Tools.path(TAKE, t), CFrame.identity
		elseif t < TOSS then
			-- (pushed off: it leaves her hand at the speed it flies with)
			local u, span = (t - LOADED) / (TOSS - LOADED), TOSS - LOADED
			local off = 4 * flight / (CATCH - TOSS) * span
			return V(HOLD_X, held - 1.10 + (3 * 1.10 - off) * u * u + (off - 2 * 1.10) * u * u * u, 0), CFrame.identity
		elseif t < CATCH then
			local u = (t - TOSS) / (CATCH - TOSS)
			return V(HOLD_X, held + flight * 4 * u * (1 - u), 0), CFrame.Angles(u * math.pi * 2, 0, 0)
		elseif t < GIVES then
			local give = 1.25 * gives(t)
			-- (it comes to rest over her shoulder's line: a heavy thing sways a little on one hand)
			return V(HOLD_X + 0.05 * math.sin((t - CATCH) * 5) * ease(CATCH, STANDS, t), held - give, 0), CFrame.identity
		end
		local u = clamp01((t - GIVES) / (LANDS - GIVES))
		if u < 1 then
			return V(mix(HOLD_X, BRING, u * u * (2 - u)), held + 2.6 * u * u * (1 - u) + (CAUGHT - held) * u * u, deep * u * u), CFrame.Angles(0, 0, -side * u * u * math.pi * 0.5)
		end
		local down = 1 - (1 - clamp01((t - LANDS) / 0.55)) ^ 2.4
		local quake = 0.04 * math.sin(t * 46) * down
		return V(BRING + quake, mix(CAUGHT, ENDS, down), deep), CFrame.Angles(0, 0, -side * math.pi * 0.5)
	end
	-- (which way off its middle her hand is, while she has it)
	local UNDER = { { TAKES, V(-0.70, -0.72, -0.16 * deep) }, { 1.80, V(-0.30, -0.95, 0) }, { LOADED, V(0, -1, 0) }, { GIVES, V(0, -1, 0) }, { GIVES + 0.14, V(-0.35, -0.93, 0) } }

	-- The men -------------------------------------------------------------------------------------------------------------
	local left: { [string]: { spot: Vector3, lift: number } } = {} -- (where each foot was when the weight went)
	local function poseMan(i: number, man: QueenKit.Bearer, t: number)
		local post = POSTS[i]
		local b, mk = man.body, man.body.tall
		local away = V(post.x, 0, post.z)
		local out = away.Unit
		local middle, turned = stoneAt(t)
		local freed, back = t - TAKES, ease(GIVES - 0.10, LANDS - 0.02, t)
		-- how far from the stone's place they stand: pushed off as the weight goes, in again under it at the end
		local ring = mix(away.Magnitude, away.Magnitude + 0.75, ease(0, 0.55, freed))
		ring = mix(ring, 2.45, back)
		local jolt = clamp01((t - CATCH - 0.02 * i) / 0.42)
		local hop = 4 * jolt * (1 - jolt)
		local gone = broughtAt(t)
		local x = if t < TAKES then BRING + CARRIED - gone else BRING
		local dir = out
		local place = V(x, 0, deep) + dir * ring
		local floor = CFrame.lookAlong(at(place), (at(V(0, 0, 0)) - at(dir)).Unit)
		local up = 0.60 * hop
		QueenKit.place(man, floor + UP * up * mk)
		local ground: CFrame = floor

		-- what he is doing, one thing into the next
		local carry = 1 - ease(0, 0.30, freed)
		local duck = during(TOSS + 0.35, CATCH - 0.10, CATCH + 0.35, CATCH + 0.95, t)
		local awe = ease(TOSS + 0.35, CATCH - 0.10, t) * (1 - ease(GIVES - 0.15, LANDS - 0.15, t)) -- (hands on the head, and there they stay)
		local under = ease(GIVES - 0.10, LANDS - 0.08, t)
		local press = 1 - (1 - clamp01((t - LANDS) / 0.55)) ^ 2.4
		local up0 = ease(0.25, 0.85, freed) * (1 - duck) * (1 - under) -- (looking up after it)
		local shake = 0.03 * math.sin(t * 49 + i * 2) * math.max(carry, press)
		local reel = during(0, 0.24, 0.40, 1.05, freed) -- (the weight is gone: arms up, over backward)
		b:hips(V(shake, -0.80 * carry - 1.05 * duck - 1.75 * press - 0.12 * under, 0.30 * carry + 0.35 * reel + 0.40 * duck) * mk,
			24 * carry + 22 * duck - 12 * reel - 6 * under + 10 * press, 0, 0)
		b:spine(V(-6 * carry - 10 * duck + 8 * reel + 6 * under - 6 * press, 0, 4 * math.sin(t * 7 + i) * carry),
			V(14 * carry + 30 * up0 - 14 * duck + 30 * under * (1 - press) - 22 * press, 0, 0))
		-- short quick steps under the load; then wherever they are pushed to, or go
		for s, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local spread = V(o * b.hipOut * mix(1.35, 1.9, math.max(duck, press)), 0, (0.45 * o * carry - 0.2 * press) * mk)
			if t < TAKES then
				local cycle = gone / 1.5 + s * 0.5 + i * 0.25
				local n = math.floor(cycle)
				local u = cycle - n
				local planted = (n + ease(0.30, 1, u) - s * 0.5 - i * 0.25) * 1.5 + 0.35
				local spot = CFrame.lookAlong(at(V(BRING + CARRIED - planted, 0, deep) + dir * ring), floor.LookVector) * spread
				local lift = 0.30 * math.sin(math.pi * clamp01((u - 0.30) / 0.70)) * mk
				left[i .. which] = { spot = spot, lift = lift }
				b:foot(which, spot, lift, 14, 22)
			else
				-- (a step out as the weight goes, a step in under it at the end)
				local u1 = clamp01((freed - 0.20 * (s - 1)) / 0.42)
				local again = math.sin(math.pi * clamp01((t - GIVES + 0.10 - 0.22 * (s - 1)) / 0.40))
				local was = left[i .. which]
				local goal = ground * spread
				local spot = if was and u1 < 1 then was.spot:Lerp(goal, u1 * u1 * (3 - 2 * u1)) else goal
				local lift = (0.34 * math.sin(math.pi * u1) + 0.26 * again) * mk + (if was then was.lift * (1 - u1) else 0)
				b:foot(which, spot + UP * up * mk, lift, 14, 24 * math.max(carry, duck, press) + 30 * hop)
			end
		end
		local chest: CFrame = b:chest()
		local topOf: CFrame = b:head()
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			b:shape(which, nil)
			-- his hands flat under the edge of it
			local low = mix(-0.62, -0.72, under)
			local flat = (at(dir) - at(V(0, 0, 0))).Unit * math.sqrt(1 - low * low) + floor.RightVector * 0.26 * o
			local c = (flat + UP * low).Unit
			local grip = at(if t > GIVES and t < LANDS then stoneAt(LANDS) else middle) + c * (R * 0.955 + 0.08) * k
			local hung = chest * V(o * (b.shoulderOut + 0.45 * mk), -1.68 * mk, -0.35 * mk)
			local thrown = chest * V(o * (b.shoulderOut + 1.0 * mk), 1.2 * mk, -0.9 * mk)
			local onHead = topOf * V(o * 0.74 * mk, 0.44 * mk, -0.05 * mk)
			local raised = chest * V(o * (b.shoulderOut + 0.10 * mk), 1.9 * mk, -0.7 * mk)
			local cover = awe
			local grips = if t < TAKES + 0.4 then carry else ease(LANDS - 0.22, LANDS, t)
			local p = hung:Lerp(thrown, reel):Lerp(onHead, cover):Lerp(raised, under):Lerp(grip, grips)
			local f = (chest:VectorToWorldSpace(V(o * 0.1, -1, -0.15))):Lerp(chest:VectorToWorldSpace(V(o * 0.4, 1, -0.2)), reel)
				:Lerp(chest:VectorToWorldSpace(V(-o * 0.5, 0.85, 0.1)), cover):Lerp(chest:VectorToWorldSpace(V(0, 0.8, 0.5)), under)
			local inward = floor.LookVector * -low + UP * math.sqrt(1 - low * low)
			f = f:Lerp(if t < TAKES + 0.4 then inward else (floor.LookVector * -0.35 + UP * 0.6 + floor.RightVector * o * 0.4), grips)
			local palm = (chest:VectorToWorldSpace(V(-o, 0, 0.1))):Lerp(chest:VectorToWorldSpace(V(0, 0.2, -1)), reel)
				:Lerp(chest:VectorToWorldSpace(V(-o, -0.3, 0)), cover):Lerp(chest:VectorToWorldSpace(V(0, 0.8, -0.6)), under):Lerp(-c, grips)
			f = if f.Magnitude > 0.05 then f.Unit else UP
			palm -= f * palm:Dot(f)
			b:hand(which, p, chest:VectorToWorldSpace(V(o, -0.5 + 0.9 * cover, 0.35)), f, if palm.Magnitude > 0.05 then palm.Unit else chest.LookVector, 1)
		end
		if t < TOSS then
			SceneFigure.face(man.face, "grit", "scream", math.max(reel, 0.35 * carry * math.abs(math.sin(t * 6 + i))))
		else
			SceneFigure.face(man.face, "calm", "scream", if press > 0 then mix(1, 0.7, press) else mix(0.35, 1, math.max(duck, awe, under)))
		end
	end

	-- She -----------------------------------------------------------------------------------------------------------------
	local function poseHer(t: number)
		local middle = stoneAt(t)
		local take = ease(0.70, TAKES - 0.03, t)
		local has = TAKES <= t and t <= GIVES + 0.10
		local load = during(1.62, LOADED, LOADED, TOSS, t)
		local fling = during(LOADED + 0.05, TOSS + 0.05, TOSS + 0.05, TOSS + 0.55, t)
		local give = gives(t)
		local waits = ease(TOSS + 0.10, TOSS + 0.45, t) * (1 - ease(CATCH, CATCH + 0.1, t))
		local bend = ease(0.70, TAKES, t) * (1 - ease(TAKES, 1.90, t)) -- (down to it, on its side)
		local shout = during(SHOUT - 0.30, SHOUT + 0.14, HUSH - 0.10, HUSH + 0.35, t)
		local after = ease(GIVES, GIVES + 0.65, t)
		local shiver = 0.012 * math.sin(t * 53) * shout
		-- (`lean` +: toward the stone's side)
		local lean = 13 * bend - 4 * load - 3 * give - 6 * after
		body:hips(V((0.30 * bend + 0.14 * load + 0.10 * give + 0.12 * shout) * side + shiver, -0.42 * bend - 0.40 * load - 1.00 * give + 0.04 * fling - 0.05, 0) * k,
			2 + 4 * bend + 3 * give - 3 * shout, 0, -lean * side * 0.6)
		local look = 1 - ease(TAKES + 0.05, 2.0, t) -- (she looks at the men as they come, not much impressed)
		local toSide = 48 * ease(0.05, 0.6, t) * look + 44 * after
		local upward = 24 * ease(1.6, TOSS, t) * (1 - ease(CATCH, CATCH + 0.5, t))
		body:spine(V(4 + 5 * shout + 3 * fling - 4 * give, 0, -lean * side * 0.7), V(upward + 8 * shout - 6 * give + 3, -toSide * side, 0))
		-- her feet: together at first, then a step toward the stone, and there they stay
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local u = if which == near then ease(0.72, 1.14, t) else ease(TAKES + 0.15, TAKES + 0.55, t)
			local wide = mix(1.10, if which == near then 2.15 else 1.75, u)
			body:foot(which, base * V(o * body.hipOut * wide, 0, mix(-0.10 * o, if which == near then -0.15 else 0.15, u) * k), 0.22 * k * math.sin(math.pi * u), mix(10, 20, u), 0)
		end
		local chest: CFrame = body:chest()
		local hipsAt = body.root.CFrame * (body.joints.Root.Attachment0 :: Attachment).CFrame * body.joints.Root.Transform
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local hip = hipsAt * V(o * (body.hipOut + 0.72 * k), 0.38 * k, -0.18 * k)
			local hipF, hipP = chest:VectorToWorldSpace(V(-o * 0.35, -0.55, -0.75)).Unit, chest:VectorToWorldSpace(V(-o, 0, 0.1))
			local elbow = chest:VectorToWorldSpace(V(o, -0.1, 0.75))
			local p, f, palm = hip, hipF, hipP
			if which == near then
				local c = Tools.path(UNDER, t).Unit
				local surface = R * mix(0.955, REST, ease(0.80, 0.98, -c.Y)) + 0.09
				-- (while it is in the air her hand waits where it will land)
				local centre = if t > TOSS and t < CATCH then V(HOLD_X, held - 0.25 * waits, 0) else middle
				local spot = at(centre + c * surface)
				local cw = at(c) - at(V(0, 0, 0))
				local reach = if t < TAKES then take elseif has then 1 else 1 - ease(GIVES + 0.10, GIVES + 0.70, t)
				-- (from her hip the hand goes out low and round, not through the skirt)
				local way = hip:Lerp(spot, reach) + (at(V(0.8, 0.15, 0.25)) - at(V(0, 0, 0))) * math.sin(math.pi * reach)
				local flatHand = ease(1.40, 1.95, t) * (1 - ease(GIVES, GIVES + 0.25, t))
				local fingers = (at(V(0.72, -0.60, 0.25)) - at(V(0, 0, 0))):Lerp(at(V(0.55, 0.0, -0.85)) - at(V(0, 0, 0)), flatHand)
				p, f, palm = way, f:Lerp(fingers.Unit, reach), palm:Lerp(-cw.Unit, reach)
				elbow = elbow:Lerp(chest:VectorToWorldSpace(V(o * 0.8, -0.55, -0.35)), reach)
			else
				-- out for balance, and with the shout a fist flung down and back
				local balance = math.max(during(1.40, LOADED, HUSH, HUSH + 0.55, t), 0)
				local outAt = chest * V(o * (body.shoulderOut + 1.75 * k), -0.75 * k, -0.45 * k)
				local fist = chest * V(o * (body.shoulderOut + 1.30 * k), -1.45 * k, 0.30 * k)
				local fly = math.max(balance, shout)
				local open = outAt:Lerp(fist, shout)
				p = hip:Lerp(open, fly) + (chest:VectorToWorldSpace(V(o * 0.35, 0, -0.2))) * k * math.sin(math.pi * fly)
				f = f:Lerp(chest:VectorToWorldSpace(V(o * 0.75, -0.55, -0.1)).Unit, fly)
				palm = palm:Lerp(chest:VectorToWorldSpace(V(0, -0.6, 0.8)), balance):Lerp(chest:VectorToWorldSpace(V(-o * 0.6, 0, 0.8)), shout)
				body:shape(which, if shout > 0.45 then "Fist" else nil)
			end
			f = f.Unit
			palm -= f * palm:Dot(f)
			body:hand(which, p, elbow, f, if palm.Magnitude > 0.05 then palm.Unit else chest.LookVector, 1)
		end
		if shout > 0 then
			SceneFigure.face(face, "calm", "scream", shout)
		else
			SceneFigure.face(face, "calm", "joy", 0.55 * during(TOSS, TOSS + 0.3, CATCH - 0.15, CATCH, t) + 0.8 * after)
		end
	end

	local GONE = CFrame.new(0, -200, 0)
	local lastAt = 0
	local function step(t: number, _: number, _: number)
		lastAt = t
		local middle, turned = stoneAt(t)
		local shown = #men > 0 or t > 0.5
		stone(if shown then CFrame.new(at(middle)) * base.Rotation * turned else GONE, V(1, 1, 1) * k, if shown then 1 else 0)
		for i, man in ipairs(men) do
			poseMan(i, man, t)
		end
		poseHer(t)
		cracks(base.Position, clamp01((t - CATCH) / 0.35), ease(CATCH, CATCH + 0.06, t) * (1 - ease(5.3, 5.75, t)))
		-- their feet, under all that weight
		for i = 1, 4 do
			once("tread" .. i, t >= 0.10 + 0.28 * i, function()
				SceneCamera.shake(0.10, 0.22, at(V(BRING, 0, deep)))
				dust(at(V(BRING + CARRIED - broughtAt(t), 0, deep)), 8)
			end)
		end
		once("toss", t >= TOSS, function()
			dust(base.Position, 26)
			petalAt.CFrame = CFrame.new(at(V(HOLD_X, top + 0.5, 0)))
			petals:Emit(12)
			SceneCamera.shake(0.25, 0.3, base.Position)
		end)
		once("catch", t >= CATCH, function()
			dust(base.Position, 110)
			bursts.splash(base.Position, 50)
			petalAt.CFrame = CFrame.new(at(V(HOLD_X, held, 0)))
			petals:Emit(34)
			SceneCamera.shake(0.5, 0.6, base.Position)
		end)
		once("lands", t >= LANDS, function()
			dust(at(V(BRING, 0, deep)), 60)
			SceneCamera.shake(0.3, 0.45, at(V(BRING, 0, deep)))
		end)
		SceneCamera.rumble(0.10 * during(SHOUT, SHOUT + 0.05, HUSH - 0.1, HUSH + 0.1, t), base.Position)
	end

	-- One camera, before them and low: over to her as she takes it, up after the stone, down with it, in on the shout, and back
	-- out for the four of them.
	local high = held + 0.62 * flight
	local EYES = { { 0, V(0.4, 3.2, 12.6) }, { TOSS - 0.2, V(-1.2, 2.1, 12.8) }, { SHOUT, V(-1.4, 2.1, 12.4) }, { 5.8, V(-0.2, 2.9, 13.0) } }
	local AIMS = { { 0, V(3.9, 3.7, 0) }, { 1.1, V(2.9, 4.0, 0) }, { TOSS - 0.1, V(1.1, 6.5, 0) }, { TOSS + 0.55, V(0.9, mix(6.6, high, 0.35), 0) }, { SHOUT, V(0.8, 6.3, 0) }, { HUSH, V(1.0, 6.1, 0) }, { LANDS + 0.1, V(2.1, 4.9, 0) }, { 5.8, V(2.3, 4.5, 0) } }
	local function view(t: number): (Vector3, Vector3, number)
		local e, a = Tools.path(EYES, t), Tools.path(AIMS, t)
		local eye, aim = at(e), at(a)
		return at(V(1.6, 4.4, 0)):Lerp(eye, if own then room else 1), aim, 62 + 22 * (1 - room)
	end

	local function clean()
		-- (played to its end: the men have the stone now, and walk it out. The folder goes with the scene, so they get their own)
		if lastAt > LANDS + 0.5 and #men == 4 and Workspace:FindFirstChild("ActedMove") ~= nil then
			local own0 = Instance.new("Folder")
			own0.Name = "QueenCarry"
			own0.Parent = Workspace
			for _, man in ipairs(men) do
				man.model.Parent = own0
			end
			local model = folder:FindFirstChild("QueenStone")
			if model then
				model.Parent = own0
			end
			local middle, turned = stoneAt(lastAt)
			local posts = {}
			for i, post in ipairs(POSTS) do
				posts[i] = (at(V(post.x, 0, post.z)) - at(V(0, 0, 0))).Unit
			end
			local good, problem = pcall(QueenCarry.start, { base = base, k = k, men = men, posts = posts, ring = 2.45 * k, centre = at(middle), turned = base.Rotation * turned, radius = R,
				stone = stone, side = (at(V(1, 0, 0)) - at(V(0, 0, 0))).Unit, seconds = SECONDS, rack = rack, figure = figure, folder = own0, handBack = handBack, back = menGo })
			if not good then
				warn("[QueenMoves] the men could not take it over: " .. tostring(problem))
				menGo()
				own0:Destroy()
			end
		else
			menGo()
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean }
end

QueenMoves.TheQueensStone = TheQueensStone

return QueenMoves
