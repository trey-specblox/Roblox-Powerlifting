--!strict
--[[
	SenpuMoves
	Client / Meet

	The celebration THE WHOLE GALE of the Gold Gale set (References/Haruki Senpu (Naruto) Study.md; user 2026-12-24: "like a
	rasangan or something"). Our own version of a ball of wind made by many hands:

		the hands   an open palm; a copy of the lifter puffs in and its hands circle over it; a small blue ball lights
		the gale    two more copies put their hands in, gold bursts off the lifter, and the ball goes up over their head, bigger
		            than they are
		the slam    a leap, and the whole of it into the floor: a dome of thin lines, a ring of dust, the biggest shake; the
		            copies are blown off their feet and burst
		the quiet   gold light, the headband's tails flying; up, and a grin, a fist held out

	PERFORMANCE: four thin-line models (about 20,000 triangles), three copies of the lifter, six emitters, for the players near.
]]

local Players = game:GetService("Players")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local OutfitTuck = require(WorldFolder:WaitForChild("OutfitTuck"))
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, arrive, clamp01, mix = Tools.ease, Tools.arrive, Tools.clamp01, Tools.mix

-- In seconds (the music's hits: art/scripts/make_senpu_sound.py)
local FIRST, OTHERS, LIGHTS, JOINS, GOLD, RAISES, HIGH, GATHERS, LEAPS, SLAM = 0.50, { 1.10, 1.32 }, 1.45, 2.05, 2.40, 2.85, 4.60, 5.15, 5.66, 6.10
local BURSTS = { 6.30, 6.42, 6.56 }
local STANDS, STOOD, FIST, LEAVE = 7.30, 7.95, 8.05, 9.05

-- THE CLOCK (user 2026-12-25: "the celebration is also too long"): 4.9 seconds in place of 9.4. The seconds above are the scene's
-- own; this says which of them is shown when: everything about twice as quick, the leap and the slam as they were.
local SHOWN = { { 0, 0.40 }, { 0.50, 1.45 }, { 0.85, 2.05 }, { 1.05, 2.40 }, { 1.25, 2.85 }, { 2.00, 4.60 }, { 2.25, 5.15 }, { 2.60, 5.66 }, { 3.04, 6.10 },
	{ 3.50, 6.60 }, { 3.85, 7.30 }, { 4.20, 7.95 }, { 4.90, 8.80 } }
local function shownAt(t: number): number
	for i = 2, #SHOWN do
		local a, b = SHOWN[i - 1], SHOWN[i]
		if t <= b[1] or i == #SHOWN then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return t
end

local SenpuMoves = {}

local function TheWholeGale(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local wide: number = body.shoulderOut
	local own = Players.LocalPlayer.Character == figure
	local head0 = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local crew = SenpuKit.crew(figure)
	-- (they were spotting: gone from the bar, the platform's own people are back at their places)
	for i = 1, 3 do
		SenpuKit.handBack(crew, i, 0)
	end
	SenpuKit.act(crew)

	local ball = SenpuKit.ball(context)
	local dome, dome2 = SenpuKit.lines(context, "GaleDome"), SenpuKit.lines(context, "GaleDome")
	local whirl, coil = SenpuKit.lines(context, "FloorWhirl"), SenpuKit.lines(context, "GaleCoil")
	local flames = SenpuKit.flames(folder, figure, k)
	local dust = SenpuKit.dust(folder, k)
	local tails, tailsRest = SenpuKit.tails(figure)
	-- (the leap out of the crouch, the slam, the copies thrown by it: each from the pose before it)
	local glide = SenpuKit.glide(body)
	local glides: { [number]: (any, number) -> () } = {}
	local look, lookOff = SenpuKit.look()
	local goldAt = Tools.spot(folder, "GoldLight")
	goldAt.CFrame = base * CFrame.new(0, 5 * k, -2.5 * k)
	local gold = Instance.new("PointLight")
	gold.Color, gold.Range, gold.Brightness, gold.Shadows = Color3.fromRGB(255, 176, 70), 26, 0, false
	gold.Parent = goldAt

	-- Where each copy stands: one at each side of the open palm, one behind the lifter; nobody between them and the camera.
	local beside = wide + 1.95 * k
	local posts = {
		base * CFrame.new(-beside, 0, -1.5 * k), base * CFrame.new(beside, 0, -1.2 * k), base * CFrame.new(0.9 * k, 0, 2.3 * k),
	}
	local palmAt = base * V(0, body.shoulder - 1.75 * k, -1.75 * k)
	local strike = base * V(0, 0.1, -2.6 * k)

	-- The ball: over the palm, up over the head, back a little, and into the floor.
	local function ballAt(t: number): (Vector3, number, number)
		local r = mix(0.12, 0.62, ease(LIGHTS, JOINS + 0.3, t)) + 3.25 * ease(RAISES, HIGH, t) + 0.35 * ease(HIGH, GATHERS, t)
		r *= 1 + 0.02 * math.sin(t * 12)
		local top = body.shoulder + 1.9 * k + r * k * 0.92
		local at = (palmAt + UP * r * k * 0.75):Lerp(base * V(0, top, -0.5 * k), ease(RAISES, HIGH - 0.4, t))
		at = at:Lerp(base * V(0, top + 1.9 * k, 0.6 * k), ease(GATHERS, LEAPS + 0.12, t))
		if t > LEAPS + 0.12 then
			local u = clamp01((t - LEAPS - 0.12) / (SLAM - LEAPS - 0.12)) ^ 1.7
			at = at:Lerp(strike + UP * 1.4 * k, u)
			r = mix(r, 2.3, u)
		end
		return at, r * k, if t < LIGHTS or t > SLAM + 0.05 then 0 else math.min(1, (t - LIGHTS) / 0.12)
	end

	-- (`now`: the real clock. What shakes and spins goes by it: by the scene's own, twice as quick since 2026-12-25, the ball
	-- and the hands buzzed, "a lot of flickering", user 2026-12-29)
	local function poseCopy(i: number, t: number, now: number)
		local clone = crew.clones[i]
		if clone == nil or not clone.shown then
			return
		end
		local b = clone.body
		local carryOver = glides[i] or SenpuKit.glide(b)
		glides[i] = carryOver
		local at, r = ballAt(t)
		if t >= SLAM then
			-- blown away: up and out, turning over backwards
			local a = t - SLAM
			local post = posts[i]
			local way = V(post.X - strike.X, 0, post.Z - strike.Z).Unit
			local floor = CFrame.lookAlong(post.Position + way * 15 * k * a, -way)
			SenpuKit.begin(clone, floor)
			b:hips(V(0, (1 + 9 * a) * a * 2.4 * k, 0), -150 * a, 40 * a, 0)
			b:spine(V(-18, 0, 0), V(-20, 0, 0))
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				local chest: CFrame = b:chest()
				b:hand(side, chest * V(out * (wide + 1.3 * k), 1.0 * k, -0.9 * k), chest:VectorToWorldSpace(V(out, 0, 0.4)), chest:VectorToWorldSpace(V(out * 0.5, 0.7, -0.5)).Unit, chest:VectorToWorldSpace(V(0, 0, -1)), 1)
			end
			carryOver("blown", 0.12)
			SceneFigure.face(clone.face, "calm", "gasp", 1)
			return
		end
		local post = posts[i]
		local toBall = V(at.X - post.X, 0, at.Z - post.Z)
		local center = base * V(0, 0, -1.2 * k)
		toBall = toBall:Lerp(V(center.X - post.X, 0, center.Z - post.Z), ease(RAISES - 0.1, RAISES + 0.4, t))
		if toBall.Magnitude < 0.2 or i == 3 then
			toBall = base.LookVector
		end
		local floor = CFrame.lookAlong(post.Position, toBall.Unit)
		SenpuKit.begin(clone, floor)
		SenpuKit.hands(clone, true, true)
		local up = ease(RAISES, HIGH - 0.5, t)
		local strain = ease(HIGH - 0.8, HIGH, t)
		local shake = 0.02 * k * strain * math.sin(now * 24 + i)
		b:hips(V(shake, -0.16 * k - 0.10 * k * strain, 0), mix(9, -4, up), 0, 0)
		b:spine(V(mix(-6, 8, up), 0, 0), V(mix(-6, 34, up), 0, 0))
		b:stand(b.hipOut * 1.5, 0.8 * k, 12)
		-- (the one behind cannot reach: both hands on the lifter's shoulders, holding them up)
		local joined = if i == 1 then ease(FIRST + 0.15, FIRST + 0.5, t) else ease(JOINS - 0.30, JOINS, t)
		for _, side in ipairs({ "Left", "Right" }) do
			local out = if side == "Right" then 1 else -1
			local chest: CFrame = b:chest()
			-- (circling over the palm; then held up at the ball)
			local a = now * 11 + (if out > 0 then 0 else math.pi)
			local round = palmAt + UP * (0.75 + 0.30 * math.sin(a)) * k + floor:VectorToWorldSpace(V(out * 0.62, 0, 0.45 + 0.16 * math.cos(a))) * k
			if i == 3 then
				round = base * V(out * (wide - 0.10 * k), body.shoulder + 0.28 * k, 0.62 * k)
			end
			local high = chest * V(out * (wide + 0.15 * k), 1.75 * k, -1.1 * k)
			local spot = (chest * V(out * (wide + 0.42 * k), -1.72 * k, -0.25 * k)):Lerp(round, joined):Lerp(high, up)
			local palm = (at - spot)
			b:hand(side, spot, floor:VectorToWorldSpace(V(out, -0.5, 0.2)), floor:VectorToWorldSpace(V(0, -1, 0)):Lerp(floor:VectorToWorldSpace(V(0, mix(0.35, 1, up), -1)).Unit, joined).Unit, if palm.Magnitude > 0.1 then palm.Unit else UP, 1)
		end
		carryOver("holds", 0.12)
		SceneFigure.face(clone.face, "calm", if t < RAISES then "grit" else "joy", ease(FIRST, LIGHTS, t))
	end

	local outfitOn = false
	local wasGold = false
	local function step(t: number, now: number)
		local at, r, there = ballAt(t)
		ball.set(at, r, now, there)

		-- The copies ------------------------------------------------------------------------------------------
		for i, when in ipairs({ FIRST, OTHERS[1], OTHERS[2] }) do
			once("comes" .. i, t >= when and crew.clones[i] ~= nil, function()
				local post = posts[i]
				SenpuKit.show(crew.clones[i], CFrame.lookAlong(post.Position, V(palmAt.X - post.X, 0, palmAt.Z - post.Z).Unit), 0.7, 0.72)
				SceneCamera.shake(0.35, 0.3, post.Position)
			end)
			once("blown" .. i, t >= BURSTS[i], function()
				SenpuKit.burst(crew.clones[i], 0.6)
			end)
			poseCopy(i, t, now)
		end

		-- The lifter -------------------------------------------------------------------------------------------
		local floor = base
		if t < LEAPS + 0.05 then
			local reach = ease(0.05, 0.42, t)
			local up = ease(RAISES, HIGH - 0.5, t)
			local bend = ease(GATHERS, LEAPS - 0.10, t)
			local strain = ease(HIGH - 1.0, HIGH, t)
			body:hips(V(0.02 * k * strain * math.sin(now * 23), (-0.10 - 0.16 * reach - 0.12 * strain - 0.55 * bend) * k, 0.25 * k * bend), mix(6 * reach, -5, up) + 6 * bend, 0, 0)
			body:spine(V(mix(-3, 9, up) + 6 * bend, 0, 0), V(mix(-14 * reach, 34, up), 0, 0))
			body:stand(body.hipOut * mix(1.1, 1.8, reach), 0.3 * k, 14)
			local chest: CFrame = body:chest()
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				local hung = chest * V(out * (wide + 0.42 * k), -1.72 * k, -0.25 * k)
				-- (the right palm under it, the left hand holding the wrist; then both arms under the weight of it)
				local low = if side == "Right" then palmAt - UP * 0.10 * k else palmAt + base:VectorToWorldSpace(V(-0.42, -0.42, 0.75)) * k
				local high = chest * V(out * (wide * 0.78), 1.95 * k, -0.45 * k)
				local spot = hung:Lerp(low, reach):Lerp(high, up)
				local fingers = (-UP):Lerp(base:VectorToWorldSpace(if side == "Right" then V(0, 0.05, -1) else V(1, 0.35, -0.5)).Unit, reach):Lerp(base:VectorToWorldSpace(V(out * 0.75, 0.25, -0.35)).Unit, up)
				body:hand(side, spot, base:VectorToWorldSpace(V(out * 0.9, -0.55, 0.2)), if fingers.Magnitude > 0.05 then fingers.Unit else -UP, UP, 1)
				body:shape(side, nil)
			end
			if t < GOLD then
				SceneFigure.face(face, "calm", "grit", reach)
			else
				SceneFigure.face(face, "grit", "scream", ease(LEAPS - 0.45, LEAPS, t))
			end
		elseif t < SLAM then
			-- in the air, the whole of it overhead and down
			local u = clamp01((t - LEAPS - 0.05) / (SLAM - LEAPS - 0.05))
			local over = ease(0.30, 1, u)
			body:hips(V(0, -0.15 * k, 0), mix(-14, 42, over), 0, 0)
			body:spine(V(mix(16, -14, over), 0, 0), V(mix(10, -8, over), 0, 0))
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				body:foot(side, floor * V(out * body.hipOut * 1.2, 0, 0.9 * k), 0.45 * k, 8, 55)
			end
			local chest: CFrame = body:chest()
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				local spot = chest * (V(out * 0.75, 2.2, 0.35):Lerp(V(out * 0.55, 0.35, -2.1), over) * k)
				body:hand(side, spot, chest:VectorToWorldSpace(V(out, 0.1, 0.2)), chest:VectorToWorldSpace(V(out * 0.2, 1, -0.2):Lerp(V(out * 0.2, 0.2, -1), over)).Unit,
					chest:VectorToWorldSpace(V(0, 0.4, -1):Lerp(V(0, -1, -0.3), over)).Unit, 1)
			end
			SenpuKit.lift(body, 2.6 * k * math.sin(math.pi * u) ^ 0.8 * (1 - ease(0.8, 1, u)))
			SceneFigure.face(face, "calm", "scream", 1)
		else
			local down = 1 - ease(STANDS, STOOD, t)
			local jolt = math.exp(-(t - SLAM) * 7)
			SenpuKit.kneel(body, floor, down, ease(6.75, 7.15, t) * (if t > STANDS then down else 1), 0.6 * jolt * math.sin(now * 32), true)
			local fist = SenpuKit.during(FIST - 0.1, FIST + 0.25, LEAVE, LEAVE + 0.3, t)
			if fist > 0 then
				local chest: CFrame = body:chest()
				body:hand("Right", (chest * V(wide + 0.42 * k, -1.72 * k, -0.30 * k)):Lerp(chest * V(wide * 0.55, 0.05 * k, -2.05 * k), fist), base:VectorToWorldSpace(V(1, -0.6, 0.1)),
					(-UP):Lerp(base:VectorToWorldSpace(V(0, 0.05, -1)), math.min(1, fist * 1.3)).Unit, base:VectorToWorldSpace(V(-1, 0, 0)), 1)
				body:shape("Right", if fist > 0.3 then "Fist" else nil)
			end
			SceneFigure.face(face, "grit", "joy", ease(7.1, 7.6, t))
		end

		glide(if t < LEAPS + 0.05 then "holds" elseif t < SLAM then "leaps" else "down", if t < SLAM then 0.12 else 0.08)

		-- The gold ----------------------------------------------------------------------------------------------
		local lit = SenpuKit.during(GOLD - 0.02, GOLD + 0.18, LEAVE, 9.35, t)
		flames(lit * (if t < SLAM then 1 else 0.75))
		gold.Brightness = 2.6 * lit * (1 + 0.8 * math.exp(-math.max(0, t - SLAM) * 3) * (if t >= SLAM then 1 else 0))
		local isGold = t >= GOLD and t < LEAVE + 0.15
		if isGold ~= wasGold then
			wasGold = isGold
			outfitOn = isGold
			OutfitTuck.show(figure, isGold)
		end
		if outfitOn and t > LEAVE - 0.2 then
			OutfitTuck.fade(figure, 1 - ease(LEAVE - 0.2, LEAVE + 0.12, t))
		end
		once("gold", t >= GOLD, function()
			dust(base.Position, 26)
			SceneCamera.shake(0.9, 0.5, base.Position)
		end)
		tails(now, 0.2 + 0.8 * ease(GOLD, RAISES, t) * (1 - 0.55 * ease(7.4, 8.6, t)))
		-- (the wind round them, from the gold to the leap)
		local wind = SenpuKit.during(GOLD, GOLD + 0.35, LEAPS, SLAM, t)
		-- (round the legs only: up at the face the bands washed the lifter out, Studio 2026-12-24)
		coil(base * CFrame.Angles(0, -now * 5.5, 0), V(3.2 * k, 2.7 * k * math.max(wind, 0.05), 3.2 * k), if wind > 0.05 then 0.24 else 0)
		local spin = SenpuKit.during(RAISES, HIGH, SLAM, SLAM + 1.1, t)
		local spread = mix(3.2, 7.5, ease(RAISES, HIGH, t)) + 6 * arrive(SLAM, SLAM + 0.7, t)
		whirl(base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, -now * 6, 0), V(spread * k, k, spread * k), spin * 0.7)
		SceneCamera.rumble((0.10 * ease(LIGHTS, JOINS, t) + 0.42 * ease(RAISES, HIGH, t)) * (1 - ease(LEAPS, SLAM, t)), base.Position)

		-- The slam ------------------------------------------------------------------------------------------------
		once("slam", t >= SLAM, function()
			dust(strike, 90)
			SceneCamera.shake(2.4, 1.3, base.Position)
		end)
		local a = clamp01((t - SLAM) / 0.95)
		local open = 1 - (1 - a) ^ 3
		dome(CFrame.new(strike) * CFrame.Angles(0, t * 1.8, 0), V(1, 0.85, 1) * mix(1.5, 10.5, open) * k, if t >= SLAM and a < 0.9 then 1 - ease(0.3, 0.9, a) else 0)
		local a2 = clamp01((t - SLAM - 0.14) / 1.0)
		dome2(CFrame.new(strike) * CFrame.Angles(0, 1 - t * 2.4, 0), V(1, 0.7, 1) * mix(1, 7.5, 1 - (1 - a2) ^ 3) * k, if a2 > 0 and a2 < 1 then 1 - ease(0.4, 1, a2) else 0)
		if own then
			look(0.85 * ease(LIGHTS, HIGH, t) * (1 - ease(SLAM - 0.05, SLAM, t)), (0.35 * ease(GOLD, GOLD + 0.3, t) * (1 - ease(RAISES, HIGH, t)) + 0.9 * ease(SLAM - 0.03, SLAM + 0.05, t)) * (1 - ease(7.6, 9.2, t)))
		end
	end

	-- ONE camera move: close on the open palm, back and down as the ball goes up over them, round with the leap, wide for the
	-- slam, and in again on the grin.
	local function view(t: number): (Vector3, Vector3)
		local round = mix(9, 3, ease(0.2, 2.6, t))
		round = mix(round, -9, ease(2.6, 5.6, t))
		round = mix(round, -4, ease(6.3, 9.0, t))
		local far = mix(9.4, 10.6, ease(0.7, 2.3, t))
		far = mix(far, 16.4, ease(2.6, 4.7, t))
		far = mix(far, 8.8, ease(6.8, 8.1, t))
		local high = mix(4.6, 3.2, ease(0.5, 2.3, t))
		high = mix(high, 1.5, ease(2.6, 4.6, t))
		high = mix(high, 3.6, ease(6.2, 8.6, t))
		local aim = mix(4.0, 4.1, ease(0.6, 2.2, t))
		aim = mix(aim, 6.6, ease(2.8, 4.5, t))
		aim = mix(aim, 2.7, ease(5.5, 6.15, t))
		aim = mix(aim, 4.0, ease(6.9, 8.5, t))
		local turn = math.rad(round)
		return base * V(math.sin(turn) * far * k, high * k, -math.cos(turn) * far * k), base * V(0, aim * k, -0.7 * k * (1 - ease(2, 4, t)))
	end

	local function clean()
		OutfitTuck.show(figure, false)
		lookOff()
		tailsRest()
		SceneFigure.face(face, "calm", "calm", 0)
		for i = 1, 3 do
			SenpuKit.handBack(crew, i, 0)
		end
		SenpuKit.act(crew)
	end
	return { step = function(t: number, _: number, _: number)
		step(shownAt(t), t)
	end, view = function(t: number)
		return view(shownAt(t))
	end, clean = clean }
end

SenpuMoves.TheWholeGale = TheWholeGale

return SenpuMoves
