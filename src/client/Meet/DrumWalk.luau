--!strict
--[[
	DrumWalk
	Client / Meet

	The Full Volume set's walk out, ON THE BEAT (References/Full Volume Set Design.md), our own character Rorik Drumm's.
	Drawn over a real walk animation (`over`), so the legs keep pace with the floor; the arms and the head are posed here.

		walk      every footfall sends a hoop out along the floor. In fours: step, step, step, CLAP over the head, and an upright
		          hoop from the palms. Every other four they cup an ear at the hall and point at the side that is late, first
		arrive    (the server's attribute ActedArrived) the sticks are in the hands: a roll on nothing at waist height, and with
		          every beat a hoop drops round them until they stand in a drum made of hoops; both sticks up, both down: the
		          drum drops flat and runs out as one brass hoop. A nod at the bar, and the hands are free

	The beat is the feet's own: each footfall is seen and the arms keep to it, whatever the body's size and speed.

	PERFORMANCE: ten hoops at the most (two small meshes each, seen a few at a time), two sticks, two emitters, no light.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, mix, clamp01, spring = Tools.ease, Tools.mix, Tools.clamp01, Tools.spring

local ARRIVED = "ActedArrived"
local STEP = 0.5 -- (a step of the walk under it: Stomp's loop of 1 s, two steps)
local CLAPS = { 3, 7 } -- (in a round of eight steps, counted from 0)
local LISTEN_FROM, LISTEN_TO = 3.9, 6.1
-- At the bar, in seconds.
local ROLL_FROM, ROLL_TO, HIT = 0.36, 1.76, 2.16
local STACK, STACK_FROM, STACK_EVERY = 5, 0.48, 0.24
local STICK = 0.85

local DrumWalk = {}

local function BeatWalk(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local wide: number = body.shoulderOut
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local feet: { any } = {}
	for _, side in ipairs({ "Left", "Right" }) do
		local foot = figure:FindFirstChild(side .. "Foot") :: BasePart?
		if foot then
			table.insert(feet, { part = foot, up = false })
		end
	end

	type Ring = { hoop: DrumKit.Hoop, at: CFrame, from: number, wide: number, takes: number, with: boolean }
	local rings: { Ring } = {}
	for i = 1, 4 do
		rings[i] = { hoop = DrumKit.hoop(context), at = CFrame.identity, from = -9, wide = 1, takes = 1, with = false }
	end
	local nextRing = 0
	local clapRing: Ring = { hoop = DrumKit.hoop(context), at = CFrame.identity, from = -9, wide = 2.7 * k, takes = 0.62, with = true }
	local stack: { DrumKit.Hoop } = {}
	local sticks = { Right = DrumKit.stick(context, STICK * k), Left = DrumKit.stick(context, STICK * k) }
	local dustAt, glintAt = Tools.spot(folder, "StepDust", V(0.4, 0.1, 0.4) * k), Tools.spot(folder, "Glints", V(0.3, 0.3, 0.3) * k)
	local dust, glints = DrumKit.dust(dustAt, 0.7 * k), DrumKit.glints(glintAt, k)

	-- The beat: footfalls counted, and how far on to the next.
	local steps, lastStep = 0, 0
	local beat = -1
	local done: { [string]: boolean } = {}
	local function once(name: string, when: boolean, what: () -> ())
		if when and not done[name] then
			done[name] = true
			what()
		end
	end

	-- The roll: when each stick is on the skin.
	local strokes: { [string]: { number } } = { Right = {}, Left = {} }
	do
		local at, right = ROLL_FROM, true
		while at < ROLL_TO do
			table.insert(strokes[if right then "Right" else "Left"], at)
			at += 0.12
			right = not right
		end
		table.insert(strokes.Right, HIT)
		table.insert(strokes.Left, HIT)
	end

	local heldAt: number? = nil -- (Studio only)
	local function step(t: number, dt: number, _: number)
		local base: CFrame = body:floor()
		local right, ahead = base.RightVector, base.LookVector
		local at = figure:GetAttribute(ARRIVED)
		local tau = if typeof(at) == "number" then math.max(Workspace:GetServerTimeNow() - at, 0) else nil
		local held = Workspace:GetAttribute("ActedHold")
		local studio = typeof(held) == "number" and RunService:IsStudio()
		if tau and studio then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end
		local arrived = tau ~= nil
		local a: number = tau or 0

		-- The feet ----------------------------------------------------------------------------------
		local function ringOut(from: CFrame, far: number, takes: number)
			nextRing = nextRing % #rings + 1
			local ring = rings[nextRing]
			ring.at, ring.from, ring.wide, ring.takes = from, t, far, takes
		end
		if not arrived then
			if studio then
				beat = t / STEP -- (held still: no feet to go by)
			else
				for _, foot in ipairs(feet) do
					local part: BasePart = foot.part
					local high = base:PointToObjectSpace(part.Position).Y - part.Size.Y / 2
					if high > 0.29 * k then
						foot.up = true
					elseif foot.up and high < 0.10 * k and t - lastStep > STEP * 0.6 then
						foot.up = false
						local ground = V(part.Position.X, base.Position.Y + 0.04, part.Position.Z)
						local strong = steps % 2 == 0
						ringOut(CFrame.new(ground), (if strong then 3.4 else 2.3) * k, if strong then 0.8 else 0.6)
						dustAt.CFrame = CFrame.new(ground)
						dust:Emit(if strong then 7 else 4)
						steps += if steps == 0 then 1 else math.max(1, math.round((t - lastStep) / STEP)) -- (one missed in a slow frame still counts)
						lastStep = t
					end
				end
				if steps > 0 then
					local now = steps - 1 + math.min((t - lastStep) / STEP, 1.2)
					beat = if beat < 0 then now else beat + dt / STEP + (now - beat - dt / STEP) * math.min(1, dt * 9)
				end
			end
		end
		for _, ring in ipairs(rings) do
			local u = (t - ring.from) / ring.takes
			DrumKit.setHoop(ring.hoop, ring.at, mix(0.5 * k, ring.wide, 1 - (1 - clamp01(u)) ^ 2.2), 0.13 * k, if u >= 0 and u < 1 then 1 - u * u else 0)
		end

		-- The arms ----------------------------------------------------------------------------------
		local round = if beat >= 0 then beat % 8 else -1
		local clapNow = math.huge -- (seconds to, below 0, or since the nearest clap)
		for _, c in ipairs(CLAPS) do
			for _, turn in ipairs({ -8, 0, 8 }) do
				local since = (round - c - turn) * STEP
				if beat >= 0 and math.abs(since) < math.abs(clapNow) and beat - since / STEP > 0 then
					clapNow = since
				end
			end
		end
		local fade = if arrived then 1 - ease(0, 0.22, a) else 1
		local listen = if beat >= 0 then ease(LISTEN_FROM, LISTEN_FROM + 0.8, round) * (1 - ease(LISTEN_TO - 0.6, LISTEN_TO, round)) * fade else 0
		local up = ease(-0.48, -0.14, clapNow) * (1 - ease(0.05, 0.42, clapNow)) * fade
		local side = if math.floor(math.max(beat, 0) / 8) % 2 == 0 then 1 else -1 -- (which side is late this time: 1 their left)
		local hop = if beat >= 0 and not arrived then 0.5 + 0.5 * math.cos(beat * math.pi * 2) else 0 -- (1 as each foot lands)

		-- At the bar, first the whole of it: how high the sticks are.
		local rolling = if arrived then ease(0.08, 0.34, a) * (1 - ease(HIT + 0.34, HIT + 0.62, a)) else 0
		local raised = if arrived then ease(ROLL_TO + 0.02, ROLL_TO + 0.26, a) * (1 - clamp01((a - HIT + 0.11) / 0.11) ^ 2) else 0
		local struck = if arrived then DrumKit.jolt(a, HIT, 6) else 0
		local nod = if arrived then math.sin(math.pi * clamp01((a - HIT - 0.46) / 0.42)) ^ 2 else 0

		if arrived then
			local still = ease(0, 0.25, a) * (1 - ease(HIT + 0.62, HIT + 0.92, a))
			body:still("Waist", still)
			body:still("Neck", still)
		end
		body:turn("Waist", 5 * up - 9 * rolling * (1 - raised) + 7 * raised - 12 * struck + 2 * hop, 9 * listen * side, 0)
		body:turn("Neck", 9 * up - 6 * hop * (1 - up) * (1 - listen) - 7 * rolling * (1 - raised) + 9 * raised - 6 * struck - 18 * nod,
			-26 * listen * side, -8 * listen * side)
		if arrived then
			if a < ROLL_TO then
				SceneFigure.face(face, "joy", "grit", ease(0.1, 0.4, a))
			elseif a < HIT + 0.3 then
				SceneFigure.face(face, "grit", "scream", ease(ROLL_TO, ROLL_TO + 0.2, a))
			else
				SceneFigure.face(face, "scream", "proud", ease(HIT + 0.3, HIT + 0.55, a))
			end
		else
			SceneFigure.face(face, "joy", "gasp", 0.7 * listen)
		end

		local chest: CFrame = body:chest()
		local shoulderY = (body.joints.RightShoulder.Attachment0 :: Attachment).CFrame.Position.Y
		local level = CFrame.lookAlong(chest.Position, ahead)
		local radius = wide + 1.20 * k
		local plane = body.hip + 0.62 * k
		for _, name in ipairs({ "Right", "Left" }) do
			local o = if name == "Right" then 1 else -1
			local across = right * o
			if rolling > 0 and arrived then
				local lifted = DrumKit.lifted(a, strokes[name])
				-- (quick small strokes; the last one from over the ear)
				local target = base * V(o * 0.50 * k, plane + 0.10 * k + 0.55 * k * lifted * (1 - raised), -math.sqrt(math.max(radius ^ 2 - (0.5 * k) ^ 2, 1)))
				local pitchLow = math.rad(-34)
				local low = DrumKit.handFor(body, name, target, ahead, pitchLow, STICK * k)
				local high = level * V(o * (wide + 0.35 * k), shoulderY + 0.95 * k, -0.75 * k)
				local spot = low:Lerp(high, raised)
				local pitch = mix(pitchLow + math.rad(16) * lifted, math.rad(52), raised)
				local after = ease(HIT + 0.30, HIT + 0.62, a)
				spot = spot:Lerp(level * V(o * (wide + 0.30 * k), shoulderY - 1.70 * k, -0.45 * k), after)
				local fingers = ahead * math.cos(pitch) + UP * math.sin(pitch)
				local where = DrumKit.playHand(body, name, spot, ahead, pitch, -across, across * 0.8 - UP * 0.7 - ahead * 0.2)
				-- (blended with the body's own standing arms at both ends)
				body:hand(name, spot, across * 0.8 - UP * 0.7 - ahead * 0.2, fingers, -across, rolling)
				local there = ease(0.24, 0.34, a) * (1 - ease(HIT + 0.26, HIT + 0.36, a))
				DrumKit.setStick(sticks[name], where, there, a > ROLL_TO)
				body:shape(name, if there > 0 then "Grip" else nil)
			else
				DrumKit.setStick(sticks[name], CFrame.identity, 0, false)
				body:shape(name, nil)
				if up > 0 then
					local meet = clamp01((clapNow + 0.15) / 0.15) ^ 2 * (1 - ease(0.05, 0.25, clapNow))
					local out = level * V(o * (wide + 1.45 * k), shoulderY + 0.30 * k, -0.45 * k)
					local over = level * V(o * mix(1.0 * k, 0.17 * k, meet), shoulderY + 1.85 * k, -0.45 * k)
					local share = clamp01(up * 2)
					local spot = out:Lerp(over, clamp01(up * 2 - 1))
					body:hand(name, spot, across * 0.9 - UP * 0.4 * (1 - up) - ahead * 0.3,
						(UP * mix(0.35, 1, up) + across * 0.4 * (1 - up) + ahead * 0.4 * (1 - up)).Unit, -across + UP * 0.05, share)
				end
				if listen > 0 and head then
					if o == -side then
						-- (the ear on the late side; the other arm points there)
						local h: CFrame = body:head()
						local s = head.Size
						body:hand(name, h * V(o * (0.5 * s.X + 0.34 * k), -0.02 * s.Y, 0.26 * k), across * 0.9 - UP * 0.6 + ahead * 0.2,
							h:VectorToWorldSpace(V(-o * 0.10, 0.96, -0.12)), h:VectorToWorldSpace(V(-o * 0.35, 0, -1)), listen)
					else
						local way = (across * 0.80 + ahead * 0.55 + UP * 0.12).Unit
						local jab = 0.16 * k * hop
						body:hand(name, level * V(o * wide, shoulderY, 0) + way * (1.75 * k + jab), -UP * 0.8 + across * 0.3, way, -UP, listen)
						body:shape(name, if listen > 0.4 then "Point" else nil)
					end
				end
			end
		end

		-- The clap's hoop, upright, going with them.
		if clapNow >= 0 and clapNow < 0.2 and clapRing.from < t - 1 and not arrived then
			clapRing.from = t - clapNow
			glintAt.CFrame = level * CFrame.new(0, shoulderY + 1.9 * k, -0.5 * k)
			glints:Emit(12)
		end
		do
			local u = (t - clapRing.from) / clapRing.takes
			DrumKit.setHoop(clapRing.hoop, level * CFrame.new(0, shoulderY + 1.9 * k, -0.5 * k) * CFrame.Angles(math.pi / 2, 0, 0),
				mix(0.35 * k, clapRing.wide, 1 - (1 - clamp01(u)) ^ 2.2), 0.13 * k, if u >= 0 and u < 1 then 1 - u * u else 0)
		end

		-- The drum of hoops ---------------------------------------------------------------------------
		if arrived then
			for i = 1, STACK do
				local hoop = stack[i]
				if hoop == nil then
					hoop = DrumKit.hoop(context)
					stack[i] = hoop
				end
				local born = STACK_FROM + (i - 1) * STACK_EVERY
				-- (the first falls to the floor, each next one lies on those before it)
				local rest = 0.06 * k + (i - 1) / (STACK - 1) * (plane - 0.06 * k)
				local fell = ease(HIT - 0.01, HIT + 0.09 + i * 0.008, a)
				local high = mix(mix(plane + 0.9 * k, rest, if a > born then spring(born, born + 0.22, a) else 0), 0.05 * k, fell)
				local lit = ease(born - 0.02, born + 0.08, a)
				local shown, size = lit, radius
				if i > 1 then
					shown *= 1 - ease(HIT + 0.08, HIT + 0.14, a)
				else
					local u = clamp01((a - HIT - 0.06) / 0.62)
					size = mix(radius, radius + 8 * k, 1 - (1 - u) ^ 2)
					shown *= 1 - u * u
				end
				DrumKit.setHoop(hoop, CFrame.new(base.Position + UP * high) * base.Rotation, size, 0.17 * k, shown)
			end
			once("sticks", a > 0.26, function()
				glintAt.CFrame = level * CFrame.new(0, shoulderY - 0.9 * k, -1.6 * k)
				glints:Emit(16)
			end)
			once("hit", a > HIT, function()
				dustAt.CFrame = CFrame.new(base.Position + UP * 0.1)
				dustAt.Size = V(radius * 1.6, 0.1, radius * 1.6)
				dust:Emit(26)
				glintAt.CFrame = base * CFrame.new(0, plane, -radius)
				glints:Emit(22)
			end)
			once("gone", a > HIT + 0.30, function()
				glintAt.CFrame = level * CFrame.new(0, shoulderY - 1.3 * k, -1.3 * k)
				glints:Emit(16)
			end)
		end
	end

	-- (the walk out has its own camera work; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		local base: CFrame = body:floor()
		return base * V(3.4 * k, 4.2 * k, -12.5 * k), base * V(0, 3.4 * k, 0)
	end

	local function clean()
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean, over = true, fadeOut = 0.35 }
end

DrumWalk.BeatWalk = BeatWalk

return DrumWalk
