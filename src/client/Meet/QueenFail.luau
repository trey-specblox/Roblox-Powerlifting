--!strict
--[[
	QueenFail
	Client / Meet

	The Warrior Queen's miss and her way off after it (References/Brunhild Study.md: in the old legend she was put to sleep behind a
	ring of fire for losing, and in the old north a queen was carried on a shield). One scene in two parts, one camera shot:

		FireFail     the bar wins and her fire gutters. As it leaves her hands the fire flares up once, shuts round her and is out.
		             Her shield stands behind her. The dress goes to ash (a plain singlet is under it: server GearModes "Asleep"), she
		             yawns, still frowning, and goes back against the shield; the spotters catch it and let it down
		ShieldLeave  they heave it over their heads and trot her out on it, feet hanging off the end. Where she waits they tip her onto
		             her feet, and she wakes. The dress is back a moment later, and they run back to their posts

	The men are copies while they act (QueenKit.bearers: the real ones are out of sight till each copy is back at his post). The men
	and the shield are kept between the two scenes (`carried`): nothing blinks where one ends and the other begins.
	Looks only: the server walks the body (MeetEntrance.carry). PERFORMANCE: four posed men, one shield, for about seven seconds.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))
local MeetSpotterAnimator = require(script.Parent:WaitForChild("MeetSpotterAnimator"))
local QueenKit = require(script.Parent:WaitForChild("QueenKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local during = SenpuKit.during

-- Seconds from the moment the bar leaves her hands (art/scripts/make_queen_sound.py FireFail)
local SHUTS, GONE, OPENS = -0.10, 0.06, 0.36
local YAWNS, YAWNED, LEANS, TIPS, LANDS = 0.52, 1.20, 1.10, 1.46, 2.00
-- Seconds into ShieldLeave
local HEAVED = 0.60
local DOWN, WAKES, STANDS = 0.42, 0.34, 0.95 -- (from when she is where she waits)

-- The shield's, at her size: as it stands behind her (its rose round her waist and head), on the floor, and over their heads, where
-- it has to go through the six-stud doorway: a little smaller each time, while it moves
local RADIUS, LAID_RADIUS, CARRIED_RADIUS = 3.40, 3.05, 2.70
local THIGH = 1.30 -- how far her hips lie in from its edge: her knees are over the edge
local OFF_FACE = 1.12 -- her middle off the shield's
local FLAT = 0.24 -- its middle over the floor when it lies there

local SWING = math.rad(230)

local QueenFail = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end
local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 0.05 then v.Unit else other
end
-- `from` turned toward `to` about the vertical, `share` of the way.
local function turned(from: Vector3, to: Vector3, share: number): Vector3
	local angle = math.atan2(from:Cross(to).Y, from:Dot(to))
	return CFrame.Angles(0, angle * share, 0):VectorToWorldSpace(from)
end

-- ---------------------------------------------------------------- the men and the shield, over both scenes

type Carried = {
	folder: Folder, figure: Model, k: number, men: { QueenKit.Bearer }, back: () -> (), handBack: (QueenKit.Bearer) -> (),
	shield: { DrumKit.Piece }, R: number, heading: Vector3, foot: Vector3, -- (heading: the way her head points; foot: the floor under her)
	lie: number, raise: number, ahead: number, -- (0 upright .. 1 flat; its middle over the floor; how far its foot is ahead of `foot`)
	under: number, phase: number, pace: number, starts: { CFrame }, at: { CFrame }, held: number, taken: boolean, done: boolean,
	eye: Vector3?, aim: Vector3?, lens: number,
}
local carried: { [Model]: Carried } = {}

local function putAway(c: Carried)
	if c.done then
		return
	end
	c.done = true
	if carried[c.figure] == c then
		carried[c.figure] = nil
	end
	c.back()
	c.folder:Destroy()
end

local function gather(figure: Model, k: number, heading: Vector3, foot: Vector3): Carried
	local old = carried[figure]
	if old then
		putAway(old)
	end
	local folder = Instance.new("Folder")
	folder.Name = "QueenOnHerShield"
	folder.Parent = Workspace
	local link = figure:FindFirstChild("MeetRack")
	local rack = if link and link:IsA("ObjectValue") then link.Value else nil
	local men, back, handBack = QueenKit.bearers(folder, foot, rack, 4)
	local props = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local found = props and props:FindFirstChild("QueenShield")
	local shield: { DrumKit.Piece } = {}
	if found and found:IsA("Model") then
		local model = found:Clone()
		model.Parent = folder
		shield = DrumKit.pieces(model)
		for _, piece in ipairs(shield) do
			piece.part.LocalTransparencyModifier = 1
			if string.find(piece.part.Name, "Enamel") then
				-- (the rose red to its heart: its pink middle showed between her legs as she stands before it)
				piece.part.Color = Color3.fromRGB(255, 92, 92)
			end
		end
	end
	local c: Carried = { folder = folder, figure = figure, k = k, men = men, back = back, handBack = handBack, shield = shield, R = RADIUS * math.min(k, 1.06),
		heading = heading, foot = foot, lie = 0, raise = 0, ahead = OFF_FACE * k, under = 0, phase = 0, pace = 0, starts = {}, at = {}, held = 0,
		taken = false, done = false, lens = 56 }
	carried[figure] = c
	return c
end

-- The shield as it is now: looking along its face, up = toward her head; and the point of its rim by her feet.
local function shieldAt(c: Carried): (CFrame, Vector3)
	local a = c.lie * math.pi / 2
	local along = UP * math.cos(a) + c.heading * math.sin(a)
	local out = -c.heading * math.cos(a) + UP * math.sin(a)
	local rim = c.foot + c.heading * c.ahead + UP * c.raise
	return CFrame.lookAlong(rim + along * c.R, out, along), rim
end

local function drawShield(c: Carried, share: number)
	local at = shieldAt(c)
	DrumKit.scaled(c.shield, at, V(1, 1, 1) * c.R / QueenKit.ShieldRadius)
	for _, piece in ipairs(c.shield) do
		piece.part.LocalTransparencyModifier = 1 - share
	end
end

-- Where man `i` belongs: beside the rim (`under` 0) or under the shield, two and two (1).
local SIDES, ROWS = { -1, 1, -1, 1 }, { -1, -1, 1, 1 }
local function postOf(c: Carried, i: number, mk: number): CFrame
	local s, row = SIDES[i], ROWS[i]
	local across = c.heading:Cross(UP)
	local a = c.lie * math.pi / 2
	local v = row * 1.38 * c.k
	local rim = c.foot + c.heading * (c.ahead + (c.R + v) * math.sin(a))
	-- (while it stands on its edge they are one behind the other, not in each other)
	local beside = rim + c.heading * (1 - math.sin(a)) * (0.55 + 1.15 * row) + across * s * (math.sqrt(c.R * c.R - v * v) + 0.80 * mk)
	local middle = c.foot + c.heading * (c.ahead + c.R)
	local below = middle + across * s * 1.38 * mk + c.heading * row * 1.45 * mk
	local spot = beside:Lerp(below, c.under)
	local look = turned(-across * s, c.heading, c.under)
	return CFrame.lookAlong(V(spot.X, c.foot.Y, spot.Z), look)
end

--[[
	The men: `comes` 0..1 running in from where they stood, `holds` 0..1 their hands on it, `strain` how heavy it is just now.
]]
local function poseMen(c: Carried, t: number, dt: number, comes: { number }, holds: number, strain: number)
	local shield = shieldAt(c)
	local across = c.heading:Cross(UP)
	for i, man in ipairs(c.men) do
		local b, mk = man.body, man.body.tall
		local post = postOf(c, i, mk)
		local from = c.starts[i]
		if from == nil then
			-- (from his own post; one who has none comes from behind the shield, out of the camera's sight)
			from = post + c.heading * (6.5 + 1.2 * ROWS[i])
			if man.spotter then
				local root, feet = MeetSpotterAnimator.standing(man.spotter)
				if root then
					from = CFrame.lookAlong(V(root.X, feet, root.Z), unit(flat(root.LookVector), c.heading))
				end
			end
			c.starts[i] = from
		end
		local u = comes[i] or 1
		local way = flat(post.Position - from.Position)
		local s = u * u * (3 - 2 * u)
		local spot = from.Position:Lerp(post.Position, s)
		local look = turned(turned(from.LookVector, unit(way, from.LookVector), ease(0, 0.22, u)), post.LookVector, ease(0.62, 1, u))
		local floor = CFrame.lookAlong(spot, look)
		local was = c.at[i]
		local moved = if was then flat(floor.Position - was.Position).Magnitude else 0
		c.at[i] = floor
		QueenKit.place(man, floor)
		local pace = if u < 1 then during(0, 0.15, 0.80, 1, u) * 0.75 else c.pace * 0.62 -- (short quick steps under a load)
		c.held = if i == 1 then c.held + moved / (SenpuKit.StridePerCycle * mk * (if u < 1 then 0.8 else 0.55)) else c.held
		SenpuKit.run(b, floor, c.held + i * 0.27, pace, false)
		local low = holds * (1 - c.under)
		local press = holds * strain * c.under
		if low > 0.01 or press > 0.01 then
			-- (down to it by the knees; and under it they give a little with every step)
			local deep = low * mix(0.10, 1.45, c.lie * (1 - ease(0.3, 2.6, c.raise))) + 0.42 * press
			local shake = 0.03 * math.sin(t * 47 + i * 2) * strain
			b:hips(V(shake, -deep * mk - 0.10 * mk * pace, 0.35 * low * mk), 26 * low * c.lie + 8 * press, 0, 0)
			b:spine(V(-14 * low * c.lie + 4 * press, 0, 0), V(18 * low - 14 * press, 0, 0))
			if pace < 0.05 then
				for _, which in ipairs({ "Left", "Right" }) do
					local o = if which == "Right" then 1 else -1
					b:foot(which, floor * V(o * b.hipOut * 1.55, 0, 0.35 * o * mk), 0, 16, 0)
				end
			end
		end
		local chest: CFrame = b:chest()
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local swing = math.sin((c.held + i * 0.27) * math.pi * 2) * o * 0.9 * pace * mk
			SenpuKit.hang(b, which, if c.under > 0.5 then 0 else swing, 1)
			if holds > 0.01 then
				-- on the rim beside him, a hand each side of him; and flat against the boards over his head
				local v = ROWS[i] * 1.38 * c.k + (floor.RightVector * o):Dot(c.heading) * 0.55 * mk
				local side = SIDES[i]
				local rim = shield * V(-side * math.sqrt(math.max(c.R * c.R - v * v, 0.2)) * 0.98 * (if shield.RightVector:Dot(across) > 0 then -1 else 1), v, 0.10)
				local top = V(0, 0, 0)
				do
					local p = floor.Position + floor.RightVector * o * (b.shoulderOut + 0.10 * mk) + c.heading * 0.12 * mk
					top = V(p.X, shield.Position.Y - 0.22 * c.k, p.Z)
				end
				local at = rim:Lerp(top, ease(0.25, 0.9, c.under))
				local fingers = unit((shield.Position - rim), floor.LookVector):Lerp(unit(c.heading * 0.75 + floor.RightVector * o * 0.35, c.heading), c.under)
				local palm = UP
				b:hand(which, at, (floor.RightVector * o * 0.8 - UP * 0.5):Lerp(floor.RightVector * o + c.heading * 0.35, c.under), unit(fingers, c.heading), unit(palm - fingers * palm:Dot(fingers), UP), holds)
			end
		end
		local how = if holds < 0.5 then "gasp" else "grit"
		SceneFigure.face(man.face, "worried", how, if holds < 0.5 then ease(0, 0.4, u) else math.max(0.55, strain))
	end
end

-- Her, against the shield as it is now: `sinks` 0..1 her knees go and she slides down it, `asleep` 0..1.
local function poseHer(c: Carried, body: any, face: any, t: number, sinks: number, asleep: number, yawn: number, leans: number, steps: number)
	local k: number = c.k
	local base: CFrame = body:floor()
	local shield, rim = shieldAt(c)
	local along, out = shield.UpVector, shield.LookVector
	local breath = math.sin(t * 2.6)
	local down = sinks * math.max(body.hip - THIGH * k, 0)
	-- (before she touches it she stands on her own feet, a hand's breadth before it)
	local goal = CFrame.lookAlong(rim + out * OFF_FACE * k, out, along)
	body:hips(V(0.05 * k * math.sin(t * 5) * (1 - sinks) * asleep, -down, 0.10 * k * leans * (1 - sinks)), -4 * leans * (1 - sinks), 0, 0)
	local rolls = (4 * math.sin(c.held * math.pi * 4) * c.pace)
	body:spine(V(7 * yawn - 7 * asleep * (1 - c.lie) + 2 * breath * asleep, 0, 0),
		V(20 * yawn - 30 * asleep * (1 - yawn) * (1 - 0.72 * c.lie), 16 * asleep * c.lie + rolls, 14 * asleep + rolls))
	local high = ease(0.5, 2.2, c.raise)
	local floorY = c.foot.Y
	for _, which in ipairs({ "Left", "Right" }) do
		local o = if which == "Right" then 1 else -1
		local side = goal.RightVector * o * body.hipOut * mix(1.25, 1.1, c.lie)
		-- on the floor before the rim; and when it is lifted, hanging off the end of it and swinging
		local on = flat(rim) - c.heading * mix(OFF_FACE, 0.55, c.lie) * k - c.heading * 0.40 * k * sinks * (1 - c.lie) + UP * floorY + side
		local swing = math.sin(t * 7.4 + o * 0.9) * (0.06 + 0.20 * c.pace) * k
		local hung = rim + side - c.heading * (0.30 * k + swing) - UP * (1.30 * k - OFF_FACE * k)
		local want = goal:PointToObjectSpace(on:Lerp(hung, high)) + V(0, 0.32 * k * math.max(0, math.sin(t * 15) * o) * steps, 0)
		body:foot(which, base * want, 0, 10, mix(90 * c.lie, 62, high))
	end
	local chest: CFrame = body:chest()
	for _, which in ipairs({ "Left", "Right" }) do
		SenpuKit.hang(body, which, 0, 1)
	end
	if yawn > 0.01 then
		-- (the back of a hand before a yawning mouth; the other arm stretches a little)
		local head: CFrame = body:head()
		body:hand("Right", head * V(0.10 * k, -0.42 * k, -1.02 * k), chest:VectorToWorldSpace(V(0.9, -0.5, -0.1)), chest:VectorToWorldSpace(V(-0.85, 0.5, 0)).Unit, chest:VectorToWorldSpace(V(0, 0, -1)), yawn)
	end
	if c.lie > 0.01 or sinks > 0.01 then
		-- one hand on her stomach, the other arm out over the shield
		local lies = math.max(c.lie, 0.35 * sinks)
		body:hand("Left", chest * V(-0.18 * k, (-1.02 + 0.03 * breath) * k, -0.98 * k), chest:VectorToWorldSpace(V(-1, -0.4, 0.15)), chest:VectorToWorldSpace(V(0.95, -0.25, 0)).Unit, chest:VectorToWorldSpace(V(0, 0, 1)), lies)
		body:hand("Right", chest * V(body.shoulderOut + 1.25 * k, (-0.62 + 0.05 * rolls) * k, 0.42 * k), chest:VectorToWorldSpace(V(0.3, -1, 0.2)), chest:VectorToWorldSpace(V(0.86, -0.42, 0.28)).Unit, chest:VectorToWorldSpace(V(0.25, 0, -1)).Unit, lies)
	end
	WukongKit.move(body, base, goal)
	SceneFigure.face(face, if asleep > 0.5 then "asleep" else "grit", if yawn > 0.01 then "yawn" else "asleep", if yawn > 0.01 then yawn else asleep)
end

local function faceOf(figure: Model): any
	local head = figure:FindFirstChild("Head")
	return { face = head and head:FindFirstChildOfClass("FaceControls") }
end
local function auraOut(figure: Model)
	figure:SetAttribute("AuraOutUntil", os.clock() + 0.6)
end

-- ---------------------------------------------------------------- the miss

function QueenFail.FireFail(context: any): any
	local body, folder, figure: Model = context.body, context.folder, context.figure
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local face = faceOf(figure)
	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 1.0
	local length: number = tonumber(lengthText) or release + 2.3
	local base: CFrame = context.base
	local told = figure:GetAttribute("ActedOut")
	local out: CFrame = if typeof(told) == "CFrame" then told else base
	-- (lying on the bench her own `floor` is far under the platform: where she will stand says how high it is)
	local floorY = out.Y
	out = CFrame.lookAlong(V(out.X, floorY, out.Z), unit(flat(out.LookVector), base.LookVector))
	local hider = ShadowKit.hider(figure)
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	local c: Carried? = nil
	local opened: number? = nil

	local from, fromLens = SceneCamera.shown()
	local eyeNow, aimNow, lensNow = from.Position, from.Position + from.LookVector * 14, fromLens
	local aimFrom = aimNow
	local shotFrom: number? = nil
	local place, room = V(6, 5.6, -10.5), 1
	local giveBack: ((number, number?) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local rackBack: (() -> ())? = nil
	local aimAt = out.Position + UP * 3.3 * k - out.LookVector * 1.2 * k
	if own then
		place, room = WukongKit.bestEye(out, aimAt, k, { V(5.5, 5.2, -11), V(-5.5, 5.2, -11), V(8.5, 5.6, -8.5), V(-8.5, 5.6, -8.5), V(3, 6.4, -11.5), V(-3, 6.4, -11.5) }, { figure, folder })
	end

	local scene: any = { stays = 1.2, fadeOut = 0.3 }
	local function step(t: number, dt: number, _: number)
		local a = t - release
		-- Her fire goes: it gutters while the bar wins, flares once, and is out
		if a < SHUTS then
			local dying = ease(-0.9, SHUTS, a)
			if dying > 0 and math.sin(t * 27) + math.sin(t * 17) < mix(-1.6, 1.2, dying) then
				figure:SetAttribute("AuraOutUntil", os.clock() + 0.09)
			end
		else
			auraOut(figure)
		end
		once("shuts", a >= SHUTS, function()
			local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
			local under = if hips then V(hips.Position.X, floorY, hips.Position.Z) else base.Position
			QueenKit.bloom(CFrame.new(under), k, false, 0, if lift == "Bench" then 1.35 else 1.2)
			if own then
				rackBack = StageClear.rack(body.root, nil, true)
			end
		end)
		once("men", a >= 0, function()
			c = gather(figure, k, -out.LookVector, out.Position)
		end)
		once("menInView", a >= 0.15 and own, SceneCamera.someoneCame)
		if opened == nil and a >= OPENS and (flat(body.root.Position - out.Position).Magnitude < 1.5 or a > 0.9) then
			opened = a
			QueenKit.bloom(out, k, true, 0, 1.25)
			hider.unhide()
		end
		if opened == nil then
			scene.over = true
			if a >= GONE then
				hider.hide(false)
			else
				SceneFigure.face(face, "grit", "gasp", ease(-0.5, -0.1, a))
			end
		end
		if c then
			-- (everything after it keeps its distance to the moment she is there again)
			local late = (opened or a) - OPENS
			local x = if opened then a - late * (1 - ease(TIPS, LANDS, a)) else math.min(a, OPENS)
			local leans = ease(LEANS, TIPS, x)
			local u = clamp01((x - TIPS) / (LANDS - TIPS))
			-- (it goes slowly, then falls, and the men take the last of it)
			local tips = u * u * (3 - 2 * u)
			c.lie = tips
			c.R = mix(RADIUS, LAID_RADIUS, tips) * math.min(k, 1.06)
			c.raise = FLAT * tips + 0.10 * k * math.sin(math.pi * clamp01((x - LANDS) / 0.16))
			c.ahead = OFF_FACE * k
			if opened then
				drawShield(c, 1)
				scene.over = false
				local yawn = during(YAWNS, YAWNS + 0.25, YAWNED - 0.20, YAWNED + 0.05, x)
				poseHer(c, body, face, t, ease(LEANS + 0.12, LANDS - 0.05, x), ease(YAWNED - 0.25, YAWNED + 0.10, x), yawn, leans, 0)
			end
			local comes = {}
			for i = 1, 4 do
				comes[i] = clamp01((a - 0.12 - 0.05 * i) / 1.12)
			end
			poseMen(c, t, dt, comes, ease(TIPS - 0.20, TIPS + 0.05, x), during(TIPS + 0.1, LANDS, LANDS + 0.1, LANDS + 0.4, x))
			once("lands", x >= LANDS, function()
				dust(out.Position - out.LookVector * 2.8 * k, 26)
				SceneCamera.shake(0.7, 0.35, out.Position)
			end)
			c.eye, c.aim, c.lens = eyeNow, aimNow, lensNow
		end
		if own and a >= SHUTS - 0.25 then
			if giveBack == nil then
				local now, lens = SceneCamera.shown()
				from, fromLens = now, lens
				aimFrom = from.Position + from.LookVector * math.max(6, (out.Position + UP * 3 * k - from.Position):Dot(from.LookVector))
				shotFrom = t
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lensNow
				end)
			end
			-- (one slow move: from wherever the lift had it to before her, and a little closer all the while)
			local s = ease(0, 1.0, t - (shotFrom or t))
			local eye = aimAt:Lerp(out * (place * k * mix(1.04, 0.95, ease(0, length, t))), room)
			eyeNow = from.Position:Lerp(eye, s)
			aimNow = aimFrom:Lerp(aimAt - UP * 0.9 * k * (if c then c.lie else 0), s)
			lensNow = mix(fromLens, 56 + 22 * (1 - room), s)
		end
	end
	local function clean()
		hider.unhide()
		if giveBack then
			giveBack(0.8, 0.6)
		end
		local screens, rack = screensBack, rackBack
		StageClear.later(function()
			if screens then
				screens()
			end
			if rack then
				rack()
			end
		end)
		SceneFigure.face(face, "calm", "calm", 0)
		-- (they wait for ShieldLeave, but not for ever: the lifter may have left)
		local mine = c
		if mine then
			task.delay(1.5, function()
				if not mine.taken then
					putAway(mine)
				end
			end)
		end
	end
	scene.step, scene.clean, scene.over = step, clean, true
	scene.view = function()
		return eyeNow, aimNow, lensNow
	end
	return scene
end

-- ---------------------------------------------------------------- the men run back

--[[
	The way they came (`trail`, from the bar to where she waits), backward: it is free. Each real one is there again in the frame
	his copy is on his spot; one who has no post goes once nobody can see him.
]]
local function runHome(c: Carried, trail: { Vector3 }, facing: CFrame)
	local began = os.clock()
	local far = { 0 }
	for i = 2, #trail do
		far[i] = far[i - 1] + (trail[i] - trail[i - 1]).Magnitude
	end
	local total = far[#far]
	local function on(s: number): Vector3
		for i = 2, #trail do
			if s <= far[i] then
				local span = far[i] - far[i - 1]
				return trail[i - 1]:Lerp(trail[i], if span > 1e-3 then (s - far[i - 1]) / span else 1)
			end
		end
		return trail[#trail]
	end
	local SPEED = 15 * c.k
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { c.figure, c.folder }
	local start, gone, unseen, out, paces = {}, {}, {}, {}, {}
	local link: RBXScriptConnection
	local function finish()
		link:Disconnect()
		QueenKit.free(finish)
		putAway(c)
	end
	for i in ipairs(c.men) do
		start[i], unseen[i], out[i], paces[i] = c.at[i] or facing, 0, 0, 0
	end
	QueenKit.busy(trail[1], finish)
	link = RunService.PreSimulation:Connect(function(dt: number)
		local a = os.clock() - began
		local left = 0
		local good, problem = pcall(function()
			for i, man in ipairs(c.men) do
				if gone[i] then
					continue
				end
				left += 1
				local b, mk = man.body, man.body.tall
				local s = SIDES[i]
				local late = 0.10 + 0.16 * (if ROWS[i] < 0 then i else i - 0.5)
				out[i] = math.max(0, a - late) * SPEED
				-- from where he let go onto the path, along it, and off it to his post
				local home: CFrame? = nil
				if man.spotter then
					local root, feet = MeetSpotterAnimator.standing(man.spotter)
					if root then
						home = CFrame.lookAlong(V(root.X, feet, root.Z), unit(flat(root.LookVector), facing.LookVector))
					end
				end
				local function pathAt(d: number): Vector3
					local p = on(math.max(total - d, 0))
					local way = unit(flat(on(math.max(total - d - 2, 0)) - on(math.min(total - d + 2, total))), V(0, 0, 0))
					local spot = p + way:Cross(UP) * s * 0.85
					return start[i].Position:Lerp(spot, ease(0, 5, d))
				end
				local spot = pathAt(math.min(out[i], total))
				local last = 0
				if home then
					local off = pathAt(total)
					last = flat(home.Position - off).Magnitude
					spot = spot:Lerp(home.Position, clamp01((out[i] - total) / math.max(last, 0.5)))
				end
				local arrived = out[i] - total - last
				local was = c.at[i]
				local step = flat(spot - was.Position)
				local look = was.LookVector
				if arrived > 0 and home then
					look = turned(look, home.LookVector, math.min(1, dt * 12))
				elseif step.Magnitude > 0.01 then
					look = turned(look, step.Unit, math.min(1, dt * 11))
				end
				local floor = CFrame.lookAlong(spot, look)
				c.at[i] = floor
				QueenKit.place(man, floor)
				paces[i] = mix(paces[i], clamp01(step.Magnitude / math.max(dt, 1e-3) / SPEED) * 0.8, math.min(1, dt * 9))
				local pace = paces[i]
				SenpuKit.run(b, floor, out[i] / (SenpuKit.StridePerCycle * mk * 0.8) + i * 0.3, pace, false)
				for _, which in ipairs({ "Left", "Right" }) do
					local o = if which == "Right" then 1 else -1
					SenpuKit.hang(b, which, math.sin((out[i] / (SenpuKit.StridePerCycle * mk * 0.8) + i * 0.3) * math.pi * 2) * o * 0.9 * pace * mk, 1)
				end
				SceneFigure.face(man.face, "worried", "calm", ease(0, 1.5, a))
				if home and arrived > 0.45 * SPEED then
					gone[i] = true
					c.handBack(man)
				elseif home == nil then
					local camera = Workspace.CurrentCamera
					local eye = camera and camera.CFrame.Position
					local seen = false
					if camera and eye then
						local _, inView = camera:WorldToViewportPoint(spot + UP * 3)
						seen = inView and (eye - spot).Magnitude < 110 and Workspace:Raycast(spot + UP * 3, eye - spot - UP * 3, params) == nil
					end
					unseen[i] = if seen then 0 else unseen[i] + dt
					if (a > 1 and unseen[i] > 0.3) or a > 25 then
						gone[i] = true
						c.handBack(man)
					end
				end
			end
		end)
		if not good then
			warn("[QueenFail] the men stopped: " .. tostring(problem))
		end
		if not good or left == 0 or c.folder.Parent == nil then
			finish()
		end
	end)
end

-- ---------------------------------------------------------------- the way off

function QueenFail.ShieldLeave(context: any): any
	local body, folder, figure: Model = context.body, context.folder, context.figure
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local base: CFrame = context.base
	local face = faceOf(figure)
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	-- (watched on its own, without the miss before it: they are there already)
	local c = carried[figure] or gather(figure, k, -base.LookVector, base.Position)
	local alone = not c.taken and c.lie == 0
	c.taken = true
	if alone then
		c.lie, c.raise, c.ahead = 1, FLAT, OFF_FACE * k
		for i = 1, 4 do
			c.starts[i] = postOf(c, i, k)
		end
	end
	local trail: { Vector3 } = { base.Position }
	local gone, was = 0, base.Position
	local arrived: number? = nil
	local stillFor = 0
	local lastAt = 0
	local aheadFrom = c.ahead
	local sent = false
	local sideEye: Vector3? = nil
	local swings, hurry = 0, 0
	local downWay: Vector3? = nil
	local eyeGoes = V(0, 0, 0)

	local from, fromLens = SceneCamera.shown()
	local eyeNow: Vector3 = if alone then from.Position else c.eye or from.Position
	local aimNow: Vector3 = if alone then base.Position + UP * 4 * k else c.aim or (from.Position + from.LookVector * 12)
	local lensNow = if alone then fromLens else c.lens
	local eyeStart = eyeNow
	local giveBack: ((number, number?) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local rackBack: (() -> ())? = nil
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure, folder, c.folder }
	params.RespectCanCollide = true

	-- The camera's own way: from where it stands to the bar, and then the way they went
	local function behind(d: number): Vector3
		local at = was
		for i = #trail, 1, -1 do
			local way = trail[i] - at
			if way.Magnitude >= d then
				return at + way.Unit * d
			end
			d -= way.Magnitude
			at = trail[i]
		end
		local way = flat(eyeStart - at)
		return if way.Magnitude > d and d > 0 then at + way.Unit * d else at + way
	end
	-- Whether a wall stands between (what is hidden from this picture, her own rack, is no wall: on the bench it was in
	-- the way at any distance, and the camera had nowhere left to be, Studio 2026-12-26)
	local seeThrough: { Instance } = { figure, folder, c.folder }
	local function blocked(aim: Vector3, eye: Vector3): boolean
		for _ = 1, 8 do
			params.FilterDescendantsInstances = seeThrough
			local hit = Workspace:Raycast(aim, eye - aim, params)
			if hit == nil then
				return false
			end
			local part = hit.Instance
			if not part:IsA("BasePart") or math.max(part.LocalTransparencyModifier, part.Transparency) < 0.9 then
				return true
			end
			table.insert(seeThrough, part)
		end
		return true
	end

	-- A wall between, or one close beside the way there (a doorway)
	local function walled(aim: Vector3, eye: Vector3): boolean
		if blocked(aim, eye) then
			return true
		end
		local across = unit(flat(eye - aim), V(0, 0, 1)):Cross(UP) * 3.6
		for step = 2, 10 do -- (closer together than a wall is thick)
			local at = aim:Lerp(eye, step / 10)
			if blocked(at, at + across) or blocked(at, at - across) then
				return true
			end
		end
		return false
	end

	-- The room beside people on the way from the camera to her
	local room: ((Vector3) -> number)? = nil
	local function roomTo(eye: Vector3, at: Vector3): number
		local least = 99
		for step = 0, 6 do
			least = math.min(least, if room then room(eye:Lerp(V(at.X, eye.Y, at.Z), step / 10)) else 99)
		end
		return least
	end

	local scene: any = { joins = true, over = false, fadeOut = 0.30 }
	local function step(t: number, dt: number, _: number)
		lastAt = t
		auraOut(figure)
		local floor: CFrame = body:floor()
		local moved = flat(floor.Position - was)
		was = floor.Position
		if moved.Magnitude < 8 then
			gone += moved.Magnitude
		end
		if (floor.Position - trail[#trail]).Magnitude > 0.8 then
			table.insert(trail, floor.Position)
		end
		local fast = clamp01((if dt > 1e-3 then moved.Magnitude / dt else 0) / 6)
		c.pace = mix(c.pace, fast, math.min(1, dt * 9))
		stillFor = if gone > 6 and fast < 0.08 then stillFor + dt else 0
		if arrived == nil and stillFor > 0.06 then
			arrived = t
		end
		local a = if arrived then t - arrived else -1

		-- (her head first, the way they go; at the end she is turned so that she stands as the server has her)
		if a >= 0 and downWay == nil then
			-- (which way they let her down: where nobody stands and no wall is, the coach waits right here)
			room = SceneCamera.people({ figure } :: { any })
			local best = -math.huge
			for _, turn in ipairs({ 0, 35, -35, 65, -65, 95, -95, 120, -120 }) do
				local way = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(c.heading)
				local across = way:Cross(UP)
				local free = 3.5
				for _, post in ipairs({ V(-1, 1, 0), V(1, 1, 0), V(-1, 3.6, 0), V(1, 3.6, 0) }) do
					free = math.min(free, (room :: any)(floor.Position + across * post.X * 3.6 * k + way * post.Y * k))
				end
				for _, side in ipairs({ -1, 1 }) do
					local hit = Workspace:Raycast(floor.Position + UP * 3, (way * 4.5 + across * side * 3.6) * k, params)
					free = math.min(free, if hit then hit.Distance - 4.5 * k else 3.5)
				end
				-- (and the camera has room before her, on this side of the door)
				local seen = false
				for _, side in ipairs({ -1, 1 }) do
					local eye = CFrame.lookAlong(floor.Position, -way) * (V(4 * side, 5.4, -10) * k)
					seen = seen or (not walled(floor.Position + UP * 3.2 * k, eye) and roomTo(eye, floor.Position) > 0.3)
				end
				-- (a stud to spare is as good as three)
				local score = math.min(free, 1) * 1.5 - math.abs(turn) / 120 + (if seen then 1.8 else 0)
				if score > best then
					best, downWay = score, way
				end
			end
		end
		local want = if a >= STANDS then -floor.LookVector elseif a >= 0 then downWay or c.heading elseif moved.Magnitude > 0.01 and gone > 0.4 then moved.Unit else c.heading
		-- (four men with a weight between them do not spin: SWING at the most, and slowly into it)
		local angle = math.atan2(c.heading:Cross(want).Y, c.heading:Dot(want))
		local most = if a >= STANDS then SWING * 2 else SWING -- (on her own feet again she turns quicker)
		local swing = math.clamp(angle * (if a >= STANDS then 12 else 7), -most, most)
		swings += math.clamp(swing - swings, -most * 7 * dt, most * 7 * dt)
		c.heading = CFrame.Angles(0, swings * dt, 0):VectorToWorldSpace(c.heading).Unit
		c.foot = floor.Position
		local tall = if c.men[1] then c.men[1].body.tall else k
		local high = 6.15 * tall
		local up = ease(0.02, HEAVED, t)
		local down = ease(0, DOWN, a)
		local rears = ease(WAKES, STANDS - 0.10, a)
		local bounce = 0.10 * math.abs(math.sin(c.held * math.pi * 2)) * c.pace
		c.raise = mix(mix(FLAT, high, up + 0.05 * math.sin(math.pi * up)) + bounce * k, FLAT, down) * (1 - rears)
		c.lie = 1 - rears
		c.under = ease(0.14, HEAVED + 0.05, t) * (1 - ease(0.02, DOWN - 0.04, a))
		c.R = mix(mix(LAID_RADIUS, RADIUS, rears), CARRIED_RADIUS, c.under) * math.min(k, 1.06)
		c.ahead = mix(mix(aheadFrom, -c.R, ease(0.10, HEAVED + 0.35, t)), OFF_FACE * k, ease(0, DOWN, a))
		drawShield(c, 1)
		local asleep = 1 - ease(WAKES + 0.12, WAKES + 0.32, a)
		poseHer(c, body, face, t, 1 - ease(WAKES + 0.05, STANDS, a), asleep, 0, asleep, if a >= STANDS then clamp01(math.abs(angle) / 0.4) else 0)
		if asleep < 1 then
			SceneFigure.face(face, "asleep", "gasp", 1 - asleep)
		end
		-- (once they run home, runHome has them: held here as well they stood still and then leapt, Studio 2026-12-26)
		if not sent then
			poseMen(c, t, dt, {}, 1 - ease(STANDS - 0.05, STANDS + 0.10, a), math.max(during(0, 0.15, HEAVED, HEAVED + 0.35, t), 0.25 + 0.25 * c.pace))
		end
		once("down", a >= DOWN, function()
			dust(c.foot + c.heading * 2.6 * k, 12)
			local sound = Instance.new("Sound")
			sound.SoundId, sound.Volume, sound.RollOffMinDistance, sound.RollOffMaxDistance = QueenKit.ShieldDown, 0.8, 12, 90
			sound.Parent = body.root
			sound:Play()
			task.delay(3, sound.Destroy, sound)
			SceneCamera.shake(0.35, 0.25, c.foot)
		end)
		once("goes", a >= STANDS - 0.06, function()
			-- (the shield goes back into the fire it came from)
			QueenKit.bloom(CFrame.new(c.foot + c.heading * 0.9 * k), k, true, 0.35, 1.2)
		end)
		if a >= STANDS then
			drawShield(c, 0)
			if not sent then
				sent = true
				runHome(c, trail, floor)
			end
		end

		if own then
			if giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				rackBack = StageClear.rack(body.root, nil, true)
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lensNow
				end)
			end
			-- It lets them get away a little, then goes after them, nearer wherever a wall would come between
			local shield = shieldAt(c)
			local aim = shield.Position + UP * mix(0.5, 1.1, c.lie) * k
			local far = mix(flat(eyeStart - base.Position).Magnitude + 2, 12.5 * k, ease(4, 16, gone))
			local eye = behind(far)
			-- (all of her shield in the picture, not only its middle: a door's edge hid her for a second, Studio 2026-12-26)
			local wide = shield.RightVector * c.R * 0.8
			local function hiddenFrom(spot: Vector3): boolean
				return blocked(aim, spot) or blocked(aim + wide, spot) or blocked(aim - wide, spot)
			end
			for _ = 1, 8 do
				eye = behind(far)
				eye = V(eye.X, floor.Y + mix(eyeStart.Y - base.Y, 10.2 * k, ease(0, 1.4, t)), eye.Z)
				if far <= 5 * k or not hiddenFrom(eye) then
					break
				end
				far = math.max(far - 1.1, 5 * k)
			end
			-- (where they put her down it looks from her side: from behind the shield would hide her)
			if a >= 0 then
				if sideEye == nil then
					-- (from before her: the men stand at the shield's sides and behind it)
					local front = CFrame.lookAlong(floor.Position, -(downWay or c.heading))
					local places = { V(4, 5.4, -10), V(-4, 5.4, -10), V(7.5, 5, -8), V(-7.5, 5, -8), V(1.5, 6, -11), V(-1.5, 6, -11), V(9.5, 5, -4.5), V(-9.5, 5, -4.5), V(3, 6, -7.5), V(-3, 6, -7.5), V(6.5, 6.5, -4), V(-6.5, 6.5, -4) }
					local open = {}
					for _, place in ipairs(places) do
						if not walled(floor.Position + UP * 3.2 * k, front * (place * k)) and roomTo(front * (place * k), floor.Position) > 0.1 then
							table.insert(open, place)
						end
					end
					local best = WukongKit.bestEye(front, floor.Position + UP * 3.2 * k, k, if #open > 0 then open else places, { figure, folder, c.folder })
					sideEye = front * (best * k)
				end
				eye = sideEye :: Vector3
				aim = floor.Position + UP * 3.2 * k + c.heading * 1.2 * k
			end
			-- (it gathers speed and loses it: a damped spring)
			-- (the first step of a scene can be a tenth of a second long: never one leap of the camera)
			hurry = mix(hurry, if a < 0 and gone > 1 and hiddenFrom(eyeNow) then 1 else 0, math.min(1, dt * 7))
			local pull = mix(5.2, 12, hurry)
			dt = math.min(dt, 1 / 30)
			local steps = math.max(1, math.ceil(dt / 0.02))
			for _ = 1, steps do
				eyeGoes += ((eye - eyeNow) * pull * pull - eyeGoes * 2 * pull) * dt / steps
				eyeNow += eyeGoes * dt / steps
			end
			aimNow = aimNow:Lerp(aim, 1 - math.exp(-dt * 8))
			lensNow = mix(lensNow, 60, 1 - math.exp(-dt * 3))
		end
	end
	local function clean()
		if giveBack then
			giveBack(0.7, 0.5)
		end
		if screensBack then
			screensBack()
		end
		if rackBack then
			rackBack()
		end
		SceneFigure.face(face, "calm", "calm", 0)
		if not sent then
			-- (called off on the way: the men are back at once)
			putAway(c)
		end
	end
	scene.step, scene.clean = step, clean
	scene.view = function()
		return eyeNow, aimNow, lensNow
	end
	return scene
end

return QueenFail
