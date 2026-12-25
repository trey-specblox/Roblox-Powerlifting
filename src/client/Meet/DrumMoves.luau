--!strict
--[[
	DrumMoves
	Client / Meet

	The Full Volume set's celebration (References/Full Volume Set Design.md), our own character Rorik Drumm's.

	THE WHOLE KIT (Legendary, 9.4 s, on a 125 beat). Every step causes the next:
		stamps   right foot, left foot: the hoop each stamp sends out along the floor lifts the drums it passes
		clap     over the head: the cymbals open and the sticks are in the hands
		play     right, left, right, left, both, and both cymbals; a drum lights and shakes when it is struck
		spin     once round, the sticks out: every drum answers as a stick passes it; the coat comes on with the spin
		gather   a deep crouch, both arms swept in: the kit runs in to the middle and is one great drumhead under the feet
		jump     the beater comes off the back and over the head, the knees up
		boom     the landing and the blow together: the drumhead drops, one wide hoop runs out, two soft ones after it
		listen   the beater stood like a staff, a hand behind the ear for the crowd, one nod

	PERFORMANCE: about 40 small mesh parts, one light, three emitters, no live meshes; on the screens of the players near.
]]

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local OutfitTuck = require(WorldFolder:WaitForChild("OutfitTuck"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))

local V = Vector3.new
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local TAU = math.pi * 2
local clamp01, ease, arrive, spring, mix, path = Tools.clamp01, Tools.ease, Tools.arrive, Tools.spring, Tools.mix, Tools.path

local BEAT = 0.48
local STAMP_R, STAMP_L, CLAP = BEAT, 2 * BEAT, 4 * BEAT
-- What is struck: seconds, hand (1 right), what ("near" drum on that side or its "cymbal").
local HITS = { { 5 * BEAT, 1, "near" }, { 5.5 * BEAT, -1, "near" }, { 6 * BEAT, 1, "near" }, { 6.5 * BEAT, -1, "near" },
	{ 7 * BEAT, 1, "near" }, { 7 * BEAT, -1, "near" }, { 8 * BEAT, 1, "cymbal" }, { 8 * BEAT, -1, "cymbal" } }
local SPIN_FROM, SPIN_TO = 8.45 * BEAT, 10.45 * BEAT
local GATHER, LEAP, BOOM = 10.6 * BEAT, 12.55 * BEAT, 14 * BEAT
local SOFT = { BOOM + BEAT * 1.5, BOOM + BEAT * 3 }
local LEAVE = 8.62
local STICK = 0.85

-- The kit, from the middle: turn from straight ahead (degrees to the right), how far, how big; the first two he plays.
local KIT = { { 60, 2.95, 0.86, STAMP_R }, { -60, 2.95, 0.86, STAMP_L }, { 100, 5.0, 1.3, STAMP_R }, { -100, 5.0, 1.3, STAMP_L },
	{ 146, 5.2, 1.62, STAMP_R }, { -146, 5.2, 1.62, STAMP_L } }
local CYMBALS = { { 52, 3.0, 1.0 }, { -52, 3.0, 1.0 }, { 120, 4.6, 1.25 }, { -120, 4.6, 1.25 } }

local DrumMoves = {}

local function TheWholeKit(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local wide: number = body.shoulderOut
	local right, ahead = base.RightVector, base.LookVector
	local head0 = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any

	local function around(degrees: number, far: number): Vector3
		local a = math.rad(degrees)
		return V(math.sin(a) * far, 0, -math.cos(a) * far)
	end
	-- Which second of the spin a stick (either hand's) points at `degrees`.
	local function turnedAt(t: number): number
		return TAU * ease(SPIN_FROM, SPIN_TO, t)
	end
	local function answered(degrees: number): number
		local t = SPIN_FROM
		while t < SPIN_TO do
			-- (he turns to his left: the right stick, from the right, sweeps to the front)
			local at = 90 - math.deg(turnedAt(t))
			for _, stick in ipairs({ at, at + 180 }) do
				if t > SPIN_FROM + 0.12 and math.abs((stick - degrees + 180) % 360 - 180) < 9 then
					return t
				end
			end
			t += 0.01
		end
		return SPIN_TO
	end

	-- The two he plays stand clear of a wide body too.
	local reachOut = math.max(wide - 0.95 * k, 0)
	local drums: { any } = {}
	for i, d in ipairs(KIT) do
		local at = around(d[1], d[2] * k) + V(math.sign(d[1]) * reachOut, 0, 0)
		local model = context.prop("RopeDrum", d[3] * k)
		if model then
			table.insert(drums, { model = model, at = at, born = d[4] + at.Magnitude / (15 * k), size = d[3] * k, turn = d[1] * 1.7, struck = {} :: { number },
				answers = answered(d[1]), pieces = DrumKit.pieces(model), i = i })
			Tools.see(model, 0)
		end
	end
	local cymbals: { any } = {}
	for i, c in ipairs(CYMBALS) do
		local at = around(c[1], c[2] * k) + V(math.sign(c[1]) * reachOut, 0, 0)
		local model = context.prop("Cymbal", c[3] * k)
		if model then
			table.insert(cymbals, { model = model, at = at, high = (if i <= 2 then body.shoulder + 0.75 * k else 5.9 * k), born = CLAP + (if i <= 2 then 0.03 else 0.16),
				size = c[3] * k, side = math.sign(c[1]), struck = {} :: { number }, answers = answered(c[1]), pieces = DrumKit.pieces(model) })
			Tools.see(model, 0)
		end
	end
	for _, hit in ipairs(HITS) do
		local list = if hit[3] == "near" then drums else cymbals
		local one = list[if hit[2] == 1 then 1 else 2]
		if one then
			table.insert(one.struck, hit[1])
		end
	end
	for _, list in ipairs({ drums, cymbals }) do
		for _, one in ipairs(list) do
			table.insert(one.struck, one.answers)
		end
	end

	local great = context.prop("GreatDrum", 1.12 * k)
	local greatPieces = if great then DrumKit.pieces(great) else {}
	local GREAT_TOP = 0.18 * 1.12 * k
	if great then
		Tools.see(great, 0)
	end
	local sticks = { Right = DrumKit.stick(context, STICK * k), Left = DrumKit.stick(context, STICK * k) }
	local BEATER = 0.80 * k
	local beater: Model? = context.prop("BigBeater", BEATER)
	if beater then
		Tools.see(beater, 0)
	end
	local HEAD_UP, GRIP_LOW, GRIP_HIGH = 3.45 * BEATER, -2.25 * BEATER, -1.15 * BEATER

	local hoops = {
		{ hoop = DrumKit.hoop(context), at = STAMP_R, from = V(0.9 * k, 0, 0), wide = 7.5 * k, takes = 0.75, high = 0.45 },
		{ hoop = DrumKit.hoop(context), at = STAMP_L, from = V(-0.9 * k, 0, 0), wide = 7.5 * k, takes = 0.75, high = 0.45 },
		{ hoop = DrumKit.hoop(context), at = BOOM, from = Vector3.zero, start = 5.0 * k, wide = 17 * k, takes = 1.05, high = 1.5 },
		{ hoop = DrumKit.hoop(context), at = SOFT[1], from = Vector3.zero, start = 5.0 * k, wide = 11 * k, takes = 0.95, high = 0.5 },
		{ hoop = DrumKit.hoop(context), at = SOFT[2], from = Vector3.zero, start = 5.0 * k, wide = 9 * k, takes = 0.95, high = 0.3 },
	}
	local clapHoop = DrumKit.hoop(context)
	local coatHoop = DrumKit.hoop(context) -- (it runs up the body as the coat comes on, and down as it goes)

	local lightAt = Tools.spot(folder, "DrumLight")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 96, 178), 15, 0, false
	light.Parent = lightAt
	local dustAt = Tools.spot(folder, "DrumDust", V(1, 0.2, 1))
	local dust = DrumKit.dust(dustAt, k)
	local ringAt = Tools.spot(folder, "BoomDust", V(9.5 * k, 0.2, 9.5 * k))
	local boomDust = DrumKit.dust(ringAt, 1.7 * k)
	local glintAt = Tools.spot(folder, "Glints", V(0.3, 0.3, 0.3))
	local glints = DrumKit.glints(glintAt, k)

	local fired: { [string]: boolean } = {}
	local function once(name: string, now: boolean, what: () -> ())
		if now and not fired[name] then
			fired[name] = true
			what()
		end
	end

	-- How high a stick is before and after each stroke (DrumKit.lifted), by hand.
	local times = { Right = {} :: { number }, Left = {} :: { number } }
	for _, hit in ipairs(HITS) do
		table.insert(times[if hit[2] == 1 then "Right" else "Left"], hit[1])
	end

	-- The beater: its hand-hold (where the lower hand is, in base studs / k) and which way its felt head points.
	local grips = { { LEAP - 0.02, V(-0.05, 5.0, -0.1) }, { LEAP + 0.20, V(0, 7.2, -0.3) }, { LEAP + 0.38, V(0, 7.6, -0.2) }, { LEAP + 0.56, V(0, 6.0, -1.8) },
		{ BOOM, V(0, 2.75, -0.95) }, { BOOM + 0.22, V(0, 2.95, -1.0) }, { BOOM + 0.6, V(0.45, 2.9, -1.05) } }
	local ways = { { LEAP - 0.02, V(-0.5, 0.95, 0.25) }, { LEAP + 0.20, V(-0.15, 0.5, 0.86) }, { LEAP + 0.38, V(0, 0.3, 0.95) }, { LEAP + 0.56, V(0, 0.62, -0.75) },
		{ BOOM, V(0, -0.42, -0.95) }, { BOOM + 0.22, V(0, -0.30, -0.98) }, { BOOM + 0.6, V(0.15, 0.1, -1) } }
	local staffX = wide / k + 1.0

	local coatOn = false
	local backAt: CFrame? = nil -- (the beater on the back, from the chest)

	local function step(t: number, dt: number)
		-- What the body does ------------------------------------------------------------------------
		local theta = turnedAt(t)
		local turned = base * CFrame.Angles(0, theta, 0)
		local liftR = ease(STAMP_R - 0.40, STAMP_R - 0.12, t) * (1 - clamp01((t - STAMP_R + 0.11) / 0.11) ^ 2)
		local liftL = ease(STAMP_L - 0.34, STAMP_L - 0.12, t) * (1 - clamp01((t - STAMP_L + 0.11) / 0.11) ^ 2)
		local jolt = DrumKit.jolt(t, STAMP_R, 9) + DrumKit.jolt(t, STAMP_L, 9)
		local playing = ease(CLAP + 0.10, CLAP + 0.40, t) * (1 - ease(SPIN_FROM - 0.08, SPIN_FROM + 0.12, t))
		local groove = playing * (0.5 - 0.5 * math.cos((t - CLAP) / BEAT * TAU))
		local gather = ease(GATHER - 0.10, GATHER + 0.42, t)
		local h, tuck = 0, 0
		if t > LEAP and t < BOOM then
			local u = (t - LEAP) / (BOOM - LEAP)
			h = 2.5 * k * 4 * u * (1 - u)
			tuck = math.sin(math.pi * clamp01(u * 1.1)) ^ 1.2
		end
		local spun = ease(SPIN_FROM, SPIN_FROM + 0.2, t) * (1 - ease(SPIN_TO - 0.2, SPIN_TO, t))
		local landed = ease(BOOM - 0.02, BOOM + 0.05, t) * (1 - ease(BOOM + 0.42, BOOM + 0.95, t))
		local down = gather * (1 - ease(LEAP - 0.16, LEAP + 0.02, t))
		local listen = ease(7.45, 7.95, t) * (1 - ease(LEAVE, LEAVE + 0.45, t))
		local nod = math.sin(math.pi * clamp01((t - 8.18) / 0.44)) ^ 2
		-- (the drumhead comes up under the feet, gives with the blow and springs back)
		local grown = if t > GATHER + 0.16 then spring(GATHER + 0.16, GATHER + 0.62, t) * (1 - ease(LEAVE + 0.02, LEAVE + 0.45, t)) else 0
		local since = t - BOOM
		local give = if since > 0 then -0.34 * k * math.exp(-since * 5) * math.cos(since * 17) else 0
		local ground = GREAT_TOP * clamp01(grown) + give * clamp01(grown)

		local out = mix(body.hipOut, body.hipOut + 0.50 * k, ease(0.0, 0.3, t))
		out = mix(out, body.hipOut + 0.62 * k, math.max(down, landed))
		out = mix(out, body.hipOut + 0.30 * k, listen)
		local crouch = (0.10 + 0.10 * jolt + 0.12 * groove + 0.10 * spun + 1.02 * down + 0.95 * landed) * k * (1 - 0.8 * listen) * (1 - ease(9.0, 9.35, t))
		local shift = (-0.26 * liftR + 0.26 * liftL + 0.10 * listen) * k
		local sit = (0.10 * playing + 0.30 * down + 0.34 * landed) * k
		body:hips(base:VectorToObjectSpace(turned:VectorToWorldSpace(V(shift, 0, sit))) + V(0, ground + h - crouch, 0),
			8 * playing + 24 * down + 20 * landed + 12 * tuck, math.deg(theta) + 3 * (liftR - liftL), 0)
		local strike = 0
		for _, list in pairs(times) do
			for _, at in ipairs(list) do
				strike = math.max(strike, DrumKit.jolt(t, at, 11))
			end
		end
		local reachUp = ease(CLAP - 0.45, CLAP - 0.05, t) * (1 - ease(CLAP + 0.05, CLAP + 0.4, t))
		local arch = ease(LEAP + 0.05, LEAP + 0.36, t) * (1 - ease(LEAP + 0.42, LEAP + 0.60, t))
		body:spine(V(-4 * jolt - 8 * strike * playing + 5 * reachUp - 14 * down + 16 * arch - 22 * landed + 2 * listen,
			7 * playing * (times.Right and math.sin((t - CLAP) / BEAT * math.pi) or 0) - 9 * listen, 0),
			V(-5 * jolt + 12 * reachUp + 7 * groove - 12 * down * (1 - ease(LEAP - 0.35, LEAP - 0.1, t)) + 14 * arch + 20 * landed + 5 * listen - 20 * nod,
				-20 * liftR + 20 * liftL + 24 * listen, 7 * listen))
		local tilt = math.deg(theta)
		for _, side in ipairs({ "Right", "Left" }) do
			local o = if side == "Right" then 1 else -1
			local lift = if side == "Right" then liftR else liftL
			-- (in the spin the feet go round in small steps, one and then the other)
			local small = 0.14 * k * spun * math.max(0, math.sin(theta * 2 + (if side == "Right" then 0 else math.pi)))
			local spotNow = turned * V(o * (out - 0.18 * k * tuck), 0, (-0.55 * lift - 0.55 * tuck + 0.10 * o * playing) * k)
			body:foot(side, spotNow + UP * (ground + h + 0.36 * k * tuck), 0.95 * k * lift + small, 14 + (if side == "Left" then tilt else -tilt),
				24 * lift * 0.4 + 26 * tuck)
		end

		-- The face: teeth set for the stamps, wide open joy while he plays, a roar with the blow, pleased with the crowd.
		if t < CLAP then
			SceneFigure.face(face, "calm", "grit", 0.8 * ease(0.1, 0.4, t))
		elseif t < GATHER then
			SceneFigure.face(face, "grit", "joy", ease(CLAP, CLAP + 0.25, t))
		elseif t < 7.4 then
			local strain = ease(LEAP + 0.30, LEAP + 0.55, t) * (1 - ease(BOOM + 0.05, BOOM + 0.25, t))
			SceneFigure.face(face, "joy", "grit", strain)
		elseif t < 8.1 then
			SceneFigure.face(face, "joy", "calm", ease(7.4, 7.8, t))
		else
			SceneFigure.face(face, "calm", "proud", ease(8.1, 8.4, t) * (1 - ease(8.9, 9.3, t)))
		end

		-- The arms -----------------------------------------------------------------------------------
		local chest: CFrame = body:chest()
		local shoulderY = chest:PointToObjectSpace(chest.Position).Y + (body.joints.RightShoulder.Attachment0 :: Attachment).CFrame.Position.Y
		local level = CFrame.lookAlong(chest.Position, turned.LookVector) -- (level with the floor, facing his way)
		local armed = ease(0.05, 0.35, t) * (1 - ease(9.0, 9.35, t))
		for _, side in ipairs({ "Right", "Left" }) do
			local o = if side == "Right" then 1 else -1
			local across = right * o
			if t < CLAP + 0.02 then
				-- (bent at the ribs for the stamps, fists closed; then out, up and together over the head)
				local up = ease(CLAP - 0.52, CLAP - 0.12, t)
				local meet = clamp01((t - CLAP + 0.15) / 0.15) ^ 2
				local low = level * V(o * (wide + 0.42 * k), shoulderY - 1.30 * k + 0.22 * k * jolt, -0.85 * k)
				local round = level * V(o * (wide + 1.55 * k), shoulderY + 0.55 * k, -0.35 * k)
				local high = level * V(o * mix(0.95 * k, 0.17 * k, meet), shoulderY + 1.85 * k, -0.42 * k)
				local spotNow = if up < 0.5 then low:Lerp(round, up * 2) else round:Lerp(high, up * 2 - 1)
				local fingers = (ahead * (1 - up) + UP * mix(0.25, 1, up) + across * 0.35 * math.sin(math.pi * up)).Unit
				body:hand(side, spotNow, across * 0.9 - UP * 0.5 * (1 - up) - ahead * 0.3, fingers, -across + UP * 0.05, armed)
				body:shape(side, if t < CLAP - 0.5 then "Fist" else nil)
			elseif t < GATHER + 0.52 then
				local up = math.max(DrumKit.lifted(t, times[side]), 1 - playing)
				local coming = ease(CLAP + 0.02, CLAP + 0.34, t)
				local target: Vector3
				local pitchLow = math.rad(-70)
				local onCymbal = t > 7.25 * BEAT
				local one = (if onCymbal then cymbals else drums)[if o == 1 then 1 else 2]
				if one and onCymbal then
					target, pitchLow = base * (one.at + V(-o * 0.55 * k, one.high + 0.05 * k, 0.25 * k)), math.rad(-38)
				elseif one then
					target = base * (one.at * 0.88 + V(0, one.top or 2.5 * k, 0))
				else
					target = level * V(o * wide, 0, -2 * k)
				end
				-- (the arm comes down first, the wrist snaps last)
				local wrist = 1 - (1 - up) ^ 2.4
				local way = (ahead + across * (if onCymbal then 0.45 else 0.10)).Unit
				local low = DrumKit.handFor(body, side, target, way, pitchLow, STICK * k)
				local high = level * V(o * (wide + 0.45 * k), shoulderY + (if onCymbal then 1.25 else 0.55) * k, -0.85 * k)
				local spotNow = low:Lerp(high, up)
				local pitch = mix(pitchLow, math.rad(34), wrist)
				-- (in the spin: both arms straight out, the sticks level over the drums)
				local open = ease(SPIN_FROM - 0.06, SPIN_FROM + 0.24, t) * (1 - ease(GATHER - 0.04, GATHER + 0.32, t))
				local sweep = ease(GATHER - 0.04, GATHER + 0.32, t)
				local mine = turned.RightVector * o
				spotNow = spotNow:Lerp(level * V(o * (wide + 1.75 * k), shoulderY - 0.15 * k, -0.45 * k), open)
				spotNow = spotNow:Lerp(level * V(o * 0.42 * k, shoulderY - 2.05 * k, -1.35 * k), sweep)
				way = way:Lerp(mine, open):Lerp(ahead - across * 0.5, sweep).Unit
				pitch = mix(mix(pitch, math.rad(-30), open), math.rad(-60), sweep)
				local palm = (-across):Lerp(turned.LookVector, open)
				local from = level * V(o * 0.20 * k, shoulderY + 1.85 * k, -0.42 * k)
				spotNow = from:Lerp(spotNow, coming)
				local stick = DrumKit.playHand(body, side, spotNow, way, pitch, palm, across * 0.9 - UP * 0.6 - ahead * 0.15)
				local there = ease(CLAP + 0.06, CLAP + 0.16, t) * (1 - ease(GATHER + 0.30, GATHER + 0.44, t))
				body:shape(side, if there > 0 then "Grip" else nil)
				DrumKit.setStick(sticks[side], stick, there, t > CLAP + 0.3 and t < GATHER + 0.2 and up < 0.9 or spun > 0.3)
			end
		end

		if t >= GATHER + 0.52 and sticks.Right.shown > 0 then
			for _, stick in pairs(sticks) do
				DrumKit.setStick(stick, CFrame.identity, 0, false)
			end
		end

		-- The beater ---------------------------------------------------------------------------------
		local G: Vector3, W: Vector3
		if t < LEAP + 0.02 then
			-- on the back, over the left shoulder
			local rel = backAt or CFrame.lookAlong(V(-0.02 * k, 0.05 * k, (figure:FindFirstChild("UpperTorso") :: BasePart).Size.Z / 2 + 0.42 * k), V(0, 0, 1), V(-0.55, 0.83, 0.05))
			backAt = rel
			local on = chest * rel
			W = on.UpVector
			G = on.Position + W * GRIP_LOW
			local drawn = ease(LEAP - 0.16, LEAP + 0.02, t)
			G = G:Lerp(base * (path(grips, LEAP) * k), drawn)
			W = W:Lerp(base:VectorToWorldSpace((path(ways, LEAP) :: Vector3).Unit), drawn).Unit
		else
			G = base * (path(grips, t) * k) + UP * (ground + h * 0.9)
			W = base:VectorToWorldSpace(path(ways, t)).Unit
			local plant = ease(BOOM + 0.45, BOOM + 1.15, t)
			if plant > 0 then
				-- (up off the skin, over to the right side, and stood on its foot)
				local standG = base * V(staffX * k, 3.5 * BEATER + GRIP_LOW + ground + 0.03, -0.62 * k)
				G = G:Lerp(standG, plant) + UP * 0.45 * k * math.sin(math.pi * plant)
				W = W:Lerp((UP + right * 0.03).Unit, ease(BOOM + 0.40, BOOM + 1.05, t)).Unit
			end
		end
		if beater then
			local middle = G - W * GRIP_LOW
			local flat = right - W * right:Dot(W)
			beater:PivotTo(CFrame.fromMatrix(middle, flat.Unit, W))
			local there = if t < SPIN_FROM + 0.42 or t > LEAVE + 0.22 then 0 else 1
			Tools.see(beater, there)
		end
		if t > GATHER + 0.40 then
			local hold = ease(GATHER + 0.44, GATHER + 0.80, t)
			local both = ease(LEAP - 0.10, LEAP + 0.12, t)
			local letGo = ease(BOOM + 0.40, BOOM + 0.62, t)
			local slide = ease(LEAP - 0.05, LEAP + 0.25, t)
			-- the left hand: over the shoulder to the shaft, draws it, slides down to the hold; then behind the ear
			if letGo < 1 then
				local upper = G + W * mix(4.05 * BEATER, -GRIP_LOW + GRIP_HIGH, slide)
				body:hold("Left", upper, W, chest:VectorToWorldSpace(V(0.2, 0.1, 1)), chest:VectorToWorldSpace(V(-0.9, 0.5, -0.2)):Lerp(-right - UP * 0.4, slide), hold * (1 - letGo), "Beater")
			end
			local cup = ease(BOOM + 0.62, BOOM + 1.20, t) * (1 - ease(LEAVE, LEAVE + 0.4, t))
			if cup > 0 and head0 then
				local hd: CFrame = body:head()
				local s = head0.Size
				body:hand("Left", hd * V(-(0.5 * s.X + 0.34 * k), -0.02 * s.Y, 0.26 * k), -right * 0.9 - UP * 0.6 + ahead * 0.2,
					hd:VectorToWorldSpace(V(0.10, 0.96, -0.12)), hd:VectorToWorldSpace(V(0.35, 0, -1)), cup)
			end
			body:shape("Left", if hold > 0.7 and letGo < 0.4 then "Grip" else nil)
			-- the right hand: up to meet it in the air, on the low hold; up the shaft when it stands
			local release = ease(LEAVE, LEAVE + 0.35, t)
			local staff = ease(BOOM + 0.45, BOOM + 1.05, t)
			body:hold("Right", G + W * mix(0, 2.35 * k, staff), W, chest:VectorToWorldSpace(V(-0.3, 0, 1)):Lerp(-right * 0.8 + ahead * 0.35, staff),
				(right - UP * 0.5):Lerp(right * 0.8 - UP * 0.8 - ahead * 0.4, staff), both * (1 - release), "Low")
			body:shape("Right", if both > 0.7 and release < 0.4 then "Grip" else nil)
		end

		-- The coat comes on with the spin -------------------------------------------------------------
		-- (all at once, in the quickest of the turn, as the hoop passes his middle: a half-seen coat shows the body through it)
		local coat = t > SPIN_FROM + 0.42 and t < LEAVE + 0.22
		if coat ~= coatOn then
			coatOn = coat
			OutfitTuck.show(figure, coat)
		end
		do
			local on, off = (t - SPIN_FROM - 0.12) / 0.60, (t - LEAVE) / 0.44
			local run = if off > 0 then off else on
			local there = if run > 0 and run < 1 then math.min(ease(0, 0.15, run), 1 - ease(0.8, 1, run)) else 0
			DrumKit.setHoop(coatHoop, base * CFrame.new(0, ground + (if off > 0 then mix(6.6, 0.1, off) else mix(0.1, 6.8, clamp01(on))) * k, 0), wide + 1.15 * k, 0.16 * k, there)
			local function sparks()
				glintAt.CFrame = CFrame.new(chest.Position)
				glints:Emit(26)
			end
			once("coatOn", t > SPIN_FROM + 0.42, sparks)
			once("coatOff", t > LEAVE + 0.22, sparks)
		end

		-- The kit ------------------------------------------------------------------------------------
		local glow, glowAt = 0, base * V(0, 2.5 * k, -2 * k)
		for _, d in ipairs(drums) do
			local up = if t > d.born then spring(d.born, d.born + 0.42, t) else 0
			local gone = ease(GATHER + 0.04 + d.i * 0.02, GATHER + 0.36 + d.i * 0.02, t)
			local shake, lit = DrumKit.struck(t, d.struck)
			local size = math.max(up, 0.02) * (1 - 0.92 * gone)
			d.top = 2.5 * d.size
			local hop = (if t > d.born then 0.55 * k * math.sin(math.pi * clamp01((t - d.born) / 0.42)) else 0) + 0.10 * k * shake * shake
			local foot = base * CFrame.new(d.at * (1 - gone * gone) + V(0, hop + 0.6 * k * math.sin(math.pi * gone), 0))
				* CFrame.Angles(0.03 * shake, math.rad(d.turn + 200 * gone), 0.03 * shake)
			DrumKit.scaled(d.pieces, foot, V(size, size * (1 - 0.05 * shake), size))
			local seen = if up > 0 and gone < 0.98 then 1 else 0
			if seen ~= d.seen then
				d.seen = seen
				Tools.see(d.model, seen)
			end
			DrumKit.light(d.pieces, lit)
			if lit > glow then
				glow, glowAt = lit, base * (d.at + V(0, d.top + 0.8 * k, 0))
			end
		end
		for i, c in ipairs(cymbals) do
			local up = if t > c.born then spring(c.born, c.born + 0.34, t) else 0
			local gone = ease(GATHER + 0.02 * i, GATHER + 0.34, t)
			local swing = 0
			for _, at in ipairs(c.struck) do
				local a = t - at
				if a > 0 then
					swing += math.exp(-a * 2.4) * math.sin(a * 15)
				end
			end
			local size = math.max(up, 0.02) * (1 - 0.9 * gone)
			local spotNow = (c.at + V(0, c.high, 0)):Lerp(V(0, 0.5 * k, 0), gone * gone)
			DrumKit.scaled(c.pieces, base * CFrame.new(spotNow) * CFrame.Angles(0, -math.rad(c.side * 40), 0) * CFrame.Angles(math.rad(-14) + 0.34 * swing, 0, math.rad(c.side * 10) + 0.12 * swing),
				V(size, size, size))
			local seen = if up > 0 and gone < 0.96 then 1 else 0
			if seen ~= c.seen then
				c.seen = seen
				Tools.see(c.model, seen)
			end
		end
		if great then
			local on = grown > 0.02
			if on ~= fired.greatSeen then
				fired.greatSeen = on
				Tools.see(great, if on then 1 else 0)
			end
			if on then
				local s = math.max(grown, 0.03)
				DrumKit.scaled(greatPieces, base * CFrame.new(0, 0.01 + math.max(give, -0.10 * k), 0) * CFrame.Angles(0, 0.6 * (1 - clamp01(grown)), 0), V(s, clamp01(grown) * 0.9 + 0.1, s))
				DrumKit.light(greatPieces, math.exp(-math.max(since, 0) * 2.6) * (if since > 0 then 1 else 0))
			end
		end

		-- What the blows send out -----------------------------------------------------------------------
		for _, ring in ipairs(hoops) do
			local a = (t - ring.at) / ring.takes
			DrumKit.setHoop(ring.hoop, base * CFrame.new(ring.from + V(0, 0.05 + (if ring.start then GREAT_TOP else 0) * (1 - clamp01(a * 3)), 0)),
				mix(ring.start or 0.8 * k, ring.wide, arrive(0, 1, a)), ring.high * k * (1 - clamp01(a)) ^ 1.3, if a > 0 and a < 1 then 1 - ease(0.55, 1, a) else 0)
		end
		do
			local a = (t - CLAP) / 0.55
			DrumKit.setHoop(clapHoop, CFrame.lookAlong(level * V(0, shoulderY + 1.85 * k, -0.42 * k), UP, ahead), mix(0.4, 3.4, arrive(0, 1, a)) * k,
				0.5 * k * (1 - clamp01(a)), if a > 0 and a < 1 then 1 - ease(0.4, 1, a) else 0)
		end
		once("r", t > STAMP_R, function()
			dustAt.CFrame = base * CFrame.new(out, 0.2, 0)
			dust:Emit(12)
		end)
		once("l", t > STAMP_L, function()
			dustAt.CFrame = base * CFrame.new(-out, 0.2, 0)
			dust:Emit(12)
		end)
		once("clap", t > CLAP, function()
			glintAt.CFrame = CFrame.new(level * V(0, shoulderY + 1.9 * k, -0.5 * k))
			glints:Emit(14)
		end)
		once("crash", t > 8 * BEAT, function()
			for _, c in ipairs({ cymbals[1], cymbals[2] }) do
				glintAt.CFrame = base * CFrame.new(c.at + V(0, c.high, 0))
				glints:Emit(8)
			end
		end)
		once("land", t > BOOM, function()
			ringAt.CFrame = base * CFrame.new(0, GREAT_TOP + 0.1, 0)
			boomDust:Emit(46)
			glintAt.CFrame = base * CFrame.new(0, 0.8 * k, -3.6 * k)
			glints:Emit(16)
		end)
		if since > 0 then
			glow, glowAt = math.exp(-since * 2.2) * 1.4, base * V(0, 2.2 * k, -3.0 * k)
		end
		lightAt.Position = glowAt
		light.Brightness = 1.7 * glow
	end

	-- ONE camera move: low in front, sliding from his left to his right while he plays; from the crouch up and back, looking
	-- down, so the drumhead opens under him; then in again on the listening face.
	local function view(t: number): (Vector3, Vector3)
		local round = mix(-34, 27, ease(0.2, 5.2, t))
		round = mix(round, -12, ease(5.2, 9.0, t))
		local far = mix(11.2, 10.6, ease(0.2, 4.6, t))
		far = mix(far, 15.4, ease(4.7, 6.3, t))
		far = mix(far, 9.6, ease(6.95, 8.7, t))
		local high = mix(2.2, 3.0, ease(0.3, 4.4, t))
		high = mix(high, 10.4, ease(4.6, 6.4, t))
		high = mix(high, 5.0, ease(6.9, 8.7, t))
		-- (it lifts a little for the jump, slowly, before and after it)
		local lookHigh = 3.7 + 1.5 * ease(5.4, 6.35, t) * (1 - ease(6.45, 7.3, t))
		local a = math.rad(round)
		return base * V(math.sin(a) * far * k, high * k, -math.cos(a) * far * k), base * V(0, lookHigh * k, 0)
	end

	local function clean()
		OutfitTuck.show(figure, false)
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean }
end

DrumMoves.TheWholeKit = TheWholeKit

return DrumMoves
