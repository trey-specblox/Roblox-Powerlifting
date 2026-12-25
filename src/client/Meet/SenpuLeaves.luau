--!strict
--[[
	SenpuLeaves
	Client / Meet

	How a lifter with MANY HANDS leaves the platform (EntranceConfig.Leaves; References/Haruki Senpu (Naruto) Study.md):

		GaleLeave   after a good lift: two copies hoist them on their shoulders and carry them all the way back to the door, a
		            third jumping along behind. There the copies burst, and they land on their own feet and walk on in
		GaleRage    after a miss, straight out of the smoke of SenpuFail: down on both knees, a fist into the floor, the scream; then the headband tied tight again,
		            up, and a smoke bomb at their feet. At the waiting spot they catch their breath, hands on their knees
		PuffRack    the bar back in the rack in two puffs; the copies stay at their posts

	After a miss the server puts the body at the waiting spot while it is out of sight, black over that moment for the lifter's
	own player. Carried, it walks the body there (EntranceConfig.Leaves `carried`, MeetEntrance.carry; ActedDoor: the door).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Puff = require(WorldFolder:WaitForChild("Puff"))
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local StationAnimationConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix

local SenpuLeaves = {}

-- What both exits have in common: gone at `gone` in smoke, there again at the waiting spot from `back`.
local function common(context: any, gone: number, back: number)
	local figure: Model = context.figure
	local k: number = context.size
	local own = figure == Players.LocalPlayer.Character
	local head = figure:FindFirstChild("Head") :: BasePart?
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tails, tailsRest = SenpuKit.tails(figure)
	local m = {
		body = context.body, k = k, own = own, figure = figure, folder = context.folder, start = context.base :: CFrame,
		face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any, once = SenpuKit.onces(), crew = SenpuKit.crew(figure),
		dust = SenpuKit.dust(context.folder, k), hider = ShadowKit.hider(figure), tails = tails, eye = context.base.Position, aim = context.base.Position, lens = nil :: number?,
	}
	for i = 1, 3 do
		SenpuKit.handBack(m.crew, i, 0)
	end
	SenpuKit.act(m.crew)
	local giveBack: ((number) -> ())? = nil
	local cleared: { () -> () } = if own and root then { StageClear.rack(root), StageClear.screens() } else {}
	local function putBack()
		for _, undo in ipairs(cleared) do
			undo()
		end
		table.clear(cleared)
	end
	m.putBack = putBack
	function m.letGo(seconds: number)
		if giveBack then
			giveBack(seconds)
			giveBack = nil
		end
	end
	function m.film(lens: number)
		if own then
			giveBack = SceneCamera.take(function()
				return m.eye, m.aim, m.lens or lens
			end)
		end
	end
	-- "here" before the smoke, "away" in it, "home" after
	function m.where(t: number, base: CFrame): string
		local held = typeof(Workspace:GetAttribute("ActedHold")) == "number"
		local moved = (base.Position - m.start.Position).Magnitude > 1.5 or (held and t > back - 0.2)
		if own then
			SceneCamera.black(ease(gone + 0.05, gone + 0.28, t) * (1 - ease(if moved then back - 0.15 else 98, if moved then back + 0.20 else 99, t)))
		end
		if t < gone then
			return "here"
		end
		if not moved or t < back then
			m.hider.hide(false)
			if moved then
				putBack()
			end
			return "away"
		end
		m.hider.unhide()
		return "home"
	end
	function m.finish(step: (number, number, number) -> ()): any
		return { step = step, view = function()
			return m.eye, m.aim
		end, clean = function()
			putBack()
			m.hider.unhide()
			tailsRest()
			if giveBack then
				giveBack(0.5)
			end
			if own then
				SceneCamera.black(0)
			end
			SenpuKit.dismiss(m.crew, 0)
			SceneFigure.face(m.face, "calm", "calm", 0)
		end, over = false, fadeOut = 0.35 }
	end
	function m.side(eye: (number) -> Vector3): number
		return if ShadowKit.clearSide(m.start.Position + UP * 3.4 * k, { { eye(1) }, { eye(-1) } }, { figure, m.folder, m.crew.folder }) == 1 then 1 else -1
	end
	return m
end

-- The whole posed body moved by `off` (world): after everything else is posed.
local function shift(body: any, off: Vector3)
	local joint = body.joints.Root
	joint.Transform = CFrame.new(body.root.CFrame:VectorToObjectSpace(off)) * joint.Transform
end

function SenpuLeaves.GaleLeave(context: any): any
	local COMES, HOIST, UPON = { 0.04, 0.14, 0.40 }, 0.36, 0.92
	local DROPS = 0.34 -- (seconds from the copies' smoke to their own feet)
	local m = common(context, math.huge, math.huge)
	local body, k: number, crew = m.body, m.k, m.crew
	local wide: number = body.shoulderOut
	local out = wide + 0.42 * k -- (each carrier's inner shoulder under a thigh)
	-- how high the hips go: the seat on the carriers' shoulders
	local seat = body.shoulder - body.hip + 0.75 * k
	local function eyeAt(side: number): Vector3
		return m.start * V(side * 4.6 * k, 2.3 * k, -12.5 * k)
	end
	local side = m.side(eyeAt)
	local from, fromLens = SceneCamera.shown()
	local reachTo = (from.Position - (m.start.Position + UP * 4 * k)).Magnitude
	local goesOn = reachTo < 26 * k
	local aimFrom = from.Position + from.LookVector * reachTo
	m.film(52)

	-- `floor`: under the lifter as they are carried; `pace` 0 standing, 1 on the move; `low` the carriers' crouch
	local function carriers(t: number, floor: CFrame, phase: number, pace: number, low: number, inward: number)
		-- (beside the lifter until the hips are above their shoulders, then in under them)
		local apart = mix(2 * wide + 0.55 * k, out, inward)
		for i = 1, 3 do
			local clone = crew.clones[i]
			if clone and clone.shown then
				local b = clone.body
				local s = if i == 1 then 1 else -1
				local hop = if i == 3 then math.abs(math.sin(t * 7.5)) * 0.9 * k else 0
				local post = if i == 3 then floor * CFrame.new(0.4 * k, 0, 3.4 * k) else floor * CFrame.new(s * apart, 0, 0.12 * k)
				SenpuKit.begin(clone, post)
				if pace > 0.03 then
					SenpuKit.run(b, post, phase + (if i == 2 then 0.5 else 0), pace * 0.55, false)
				else
					b:hips(V(0, -0.36 * b.hip * low, 0), 18 * low, 0, 0)
					b:spine(V(-6 * low, 0, 0), V(8 * low, 0, 0))
					b:stand(b.hipOut * 1.35, 0.3 * k, 10)
				end
				local chest: CFrame = b:chest()
				if i == 3 then
					SenpuKit.hands(clone, false, false)
					for _, which in ipairs({ "Left", "Right" }) do
						local o = if which == "Right" then 1 else -1
						b:hand(which, chest * V(o * (wide + 0.35 * k), (1.7 + 0.25 * math.sin(t * 15 + o)) * k, -0.4 * k), chest:VectorToWorldSpace(V(o, -0.3, 0.1)), UP, chest:VectorToWorldSpace(V(0, 0, -1)), 1)
					end
					SenpuKit.lift(b, hop)
				else
					SenpuKit.hands(clone, true, true)
					for _, which in ipairs({ "Left", "Right" }) do
						local o = if which == "Right" then 1 else -1
						if o == -s then
							-- (the inner hand on the thigh they carry)
							b:hand(which, floor * V(s * 0.62 * k, body.shoulder - 0.36 * b.hip * low + 0.55 * k, -1.35 * k), chest:VectorToWorldSpace(V(0, -0.5, -0.8)), floor:VectorToWorldSpace(V(-s * 0.8, 0.5, 0.2)).Unit, -UP, ease(HOIST - 0.2, UPON, t))
						else
							SenpuKit.hang(b, which, 0.45 * k * pace * math.sin(phase * math.pi * 2))
						end
					end
				end
				SceneFigure.face(clone.face, if low > 0.3 then "grit" else "joy", "joy", 1)
			end
		end
	end

	-- the lifter sitting up there (`sits` 0..1), one fist in the air, the other hand on a carrier's head
	local function ride(t: number, floor: CFrame, sits: number, bounce: number)
		local hipUp: number = body.hip
		body:hips(V(0, 0, 0), 0, 0, 3 * math.sin(t * 6) * sits)
		body:spine(V(5 * sits, 0, 0), V(10 * sits, 0, 0))
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local kick = 0.12 * math.sin(t * 9 + o) * sits
			body:foot(which, floor * V(o * body.hipOut * mix(1.2, 1.35, sits), 0, -(0.46 + kick) * hipUp * sits), 0.46 * hipUp * sits, 6, 22 * sits)
		end
		local chest: CFrame = body:chest()
		local hung = chest * V(wide + 0.42 * k, -1.72 * k, -0.30 * k)
		local pump = 0.28 * k * math.sin(t * 9)
		body:hand("Right", hung:Lerp(chest * V(wide + 0.25 * k, 2.35 * k + pump, -0.3 * k), sits), floor:VectorToWorldSpace(V(1, -0.4, 0.1)), (-UP):Lerp(UP, sits * 0.95 + 0.02).Unit, floor:VectorToWorldSpace(V(-0.4, 0, -0.9)).Unit, 1)
		body:shape("Right", if sits > 0.3 then "Fist" else nil)
		local left = chest * V(-(wide + 0.42 * k), -1.72 * k, -0.30 * k)
		body:hand("Left", left:Lerp(floor * V(-out, body.hip + 0.95 * k, -0.15 * k), sits), floor:VectorToWorldSpace(V(-1, 0.2, 0.4)), (-UP):Lerp(floor:VectorToWorldSpace(V(-0.55, -0.35, -0.6)).Unit, sits).Unit, floor:VectorToWorldSpace(V(1, 0, 0)):Lerp(-UP, sits).Unit, 1)
		SceneFigure.face(m.face, "proud", "joy", math.max(sits, 0.3))
		return bounce
	end

	local told = m.figure:GetAttribute("ActedDoor")
	local door: Vector3? = if typeof(told) == "Vector3" then told else nil
	local scene: any = nil
	local far, was, phase = 0, m.start.Position, 0
	local letDown: number? = nil
	local eye: Vector3? = nil
	local function step(t: number, dt: number, _: number)
		local floor: CFrame = body:floor()
		local step3 = floor.Position - was
		was = floor.Position
		local moved = V(step3.X, 0, step3.Z).Magnitude
		far += moved
		phase += moved / (SenpuKit.StridePerCycle * k * 0.55)
		local pace = clamp01((if dt > 1e-3 then moved / dt else 0) / 6)
		m.pace = mix(m.pace or 0, pace, math.min(1, dt * 8))
		m.tails(t, 0.3 + 0.4 * m.pace)
		-- (put down a few steps short of the door: two abreast with one on top do not go through it)
		if letDown == nil and t > UPON + 0.4 then
			local short = if door then V(door.X - floor.X, 0, door.Z - floor.Z).Magnitude < 7.5 * k else t > 4.2
			if short or t > 16 then
				letDown = t
			end
		end
		local low = ease(HOIST - 0.24, HOIST, t) * (1 - ease(HOIST + 0.05, UPON, t))
		for i, at in ipairs(COMES) do
			m.once("comes" .. i, t >= at and crew.clones[i] ~= nil, function()
				local s = if i == 1 then 1 else -1
				SenpuKit.show(crew.clones[i], if i == 3 then m.start * CFrame.new(0.4 * k, 0, 3.4 * k) else m.start * CFrame.new(s * (2 * wide + 0.55 * k), 0, 0.12 * k), 0.6)
				SceneCamera.shake(0.3, 0.3, m.start.Position)
			end)
		end
		local sits = ease(HOIST, UPON, t)
		if letDown then
			local a = t - letDown
			m.once("smoke", true, function()
				for i = 1, 3 do
					SenpuKit.burst(crew.clones[i], if i == 1 then 0.8 else 0)
				end
				SceneCamera.shake(0.5, 0.4, floor.Position)
			end)
			-- down through the smoke onto their own feet, and the walk they are in takes over
			ride(t, floor, 1 - ease(0.05, DROPS, a), 0)
			shift(body, UP * seat * (1 - clamp01(a / DROPS) ^ 2))
			scene.share = 1 - ease(DROPS - 0.06, DROPS + 0.24, a)
			m.once("lands", a >= DROPS, function()
				m.dust(floor.Position, 18)
				SceneCamera.shake(0.6, 0.35, floor.Position)
				m.letGo(0.9)
			end)
			-- (once the camera has glided past where the rack stands)
			m.once("rack", a >= DROPS + 1.0, m.putBack)
			SceneFigure.face(m.face, "joy", "proud", ease(DROPS, DROPS + 0.5, a))
		else
			carriers(t, floor, phase, m.pace, low, ease(HOIST + 0.12, UPON, t))
			ride(t, floor, sits, 0)
			local over = 0.35 * k * math.sin(clamp01((t - HOIST) / (UPON - HOIST + 0.25)) * math.pi) * sits
			shift(body, UP * (seat * sits + over + 0.12 * k * math.abs(math.sin(phase * math.pi * 2)) * m.pace))
			m.once("hoist", t >= UPON - 0.1, function()
				SceneCamera.shake(0.7, 0.4, m.start.Position)
			end)
		end
		-- One shot: from where the celebration left the camera round to the front, then it only turns with them, and comes along
		-- behind when they get far
		local front = eyeAt(side)
		local n = ease(0, UPON, t)
		local aim = floor.Position + UP * mix(3.7, 5.4, sits) * k
		if t < UPON then
			eye = if goesOn then from.Position:Lerp(front, n) else front
			m.aim = if goesOn then aimFrom:Lerp(aim, n) else aim
			m.lens = if goesOn then mix(fromLens, 52, n) else 52
		else
			local now = eye or front
			local off = now - aim
			local most = 15 * k
			if off.Magnitude > most then
				local goal = aim + off.Unit * most
				now = now:Lerp(V(goal.X, math.max(goal.Y, m.start.Y + 4.5 * k), goal.Z), math.min(1, dt * 4))
			end
			eye = now
			m.aim = m.aim:Lerp(aim, math.min(1, dt * 9))
			m.lens = 52
		end
		m.eye = eye :: Vector3
	end
	scene = m.finish(step)
	return scene
end

-- The shot the miss ends in and this one begins in (`floor`: where they come out of the smoke).
SenpuLeaves.RageLens = 50
function SenpuLeaves.rageView(floor: CFrame, k: number, side: number): (Vector3, Vector3)
	return floor * V(side * 4.4 * k, 1.9 * k, -8.8 * k), floor * V(0, 3.6 * k, 0)
end
function SenpuLeaves.rageSide(floor: CFrame, k: number, skip: { Instance }): number
	return if ShadowKit.clearSide(floor.Position + UP * 3.4 * k, { { (SenpuLeaves.rageView(floor, k, 1)) }, { (SenpuLeaves.rageView(floor, k, -1)) } }, skip) == 1 then 1 else -1
end
local function crewOf(m: any): Instance
	return m.crew.folder
end
-- How they come out of it, `a` seconds in: bent, the arms hanging, a sway. (GaleRage's own first moment.)
function SenpuLeaves.stagger(body: any, floor: CFrame, a: number)
	local k: number = body.tall
	body:hips(V(0.05 * k * math.sin(a * 5), -0.10 * k, 0), 8, 0, 2 * math.sin(a * 5))
	body:spine(V(-6, 0, 0), V(-22, 0, 0))
	for _, which in ipairs({ "Left", "Right" }) do
		local o = if which == "Right" then 1 else -1
		body:foot(which, floor * V(o * body.hipOut * 1.35, 0, 0), 0, 9, 0)
	end
	local chest: CFrame = body:chest()
	for _, which in ipairs({ "Right", "Left" }) do
		local o = if which == "Right" then 1 else -1
		body:hand(which, chest * V(o * (body.shoulderOut + 0.50 * k), -1.62 * k, -0.40 * k), floor:VectorToWorldSpace(V(o * 0.9, -0.05, 0.45)), floor:VectorToWorldSpace(V(-o * 0.1, -1, -0.2)).Unit,
			floor:VectorToWorldSpace(V(-o, 0, 0.1)).Unit, 1)
	end
end

function SenpuLeaves.GaleRage(context: any): any
	local GONE, BACK = 3.22, 3.70
	local KNEES, UPS, SLAM, SCREAM, SPENT = 0.36, 0.62, 0.86, 0.98, 2.00
	local TIES, PULLS, RISES, STOOD, THROWS = 2.08, 2.48, 2.44, 2.84, 3.10
	-- (the picture SenpuFail ended on: this goes on from it)
	local from, fromLens = SceneCamera.shown()
	local m = common(context, GONE, BACK)
	local figure: Model = context.figure
	local body, k: number, floor: CFrame = m.body, m.k, m.start
	local wide: number, hipUp: number, hipOut: number = body.shoulderOut, body.hip, body.hipOut
	local look, lookOff = SenpuKit.look()
	local side = SenpuLeaves.rageSide(floor, k, { figure, m.folder, crewOf(m) })
	local reachTo = (from.Position - (floor.Position + UP * 3 * k)).Magnitude
	local goesOn = reachTo < 24 * k
	local aimFrom = from.Position + from.LookVector * reachTo
	m.film(SenpuLeaves.RageLens)

	local function step(t: number, _: number, _: number)
		local where = m.where(t, body:floor())
		-- (their aura is out since the miss, and comes back with the scream)
		figure:SetAttribute("AuraOutUntil", if t < SCREAM then os.clock() + 0.5 else 0)
		m.tails(t, 0.15 + 0.7 * ease(SCREAM, SCREAM + 0.2, t) * (1 - ease(SPENT, SPENT + 0.4, t)))
		if where == "away" then
			-- (once it is dark)
			if t >= GONE + 0.28 then
				local base: CFrame = body:floor()
				m.eye, m.aim = base * V(-8.8, 5.4, -3.6), base * V(0, 3.0 * k, 0)
			end
			return
		end
		if where == "home" then
			-- hands on the knees, the back heaving
			local base: CFrame = body:floor()
			m.once("home", true, function()
				Puff.burst(base.Position + UP * 2.4 * k, 5 * k, 0.6)
				SceneCamera.shake(0.35, 0.3, base.Position)
			end)
			local bent = 1 - ease(4.45, 4.85, t)
			local breath = math.sin((t - BACK) * 8.2)
			body:hips(V(0, -0.55 * k * bent, 0.35 * k * bent), (34 + 2 * breath) * bent, 0, 0)
			body:spine(V((-12 + 5 * breath) * bent, 0, 0), V((-6 + 5 * breath) * bent, 0, 0))
			body:stand(hipOut * 1.5, 0, 12)
			local chest: CFrame = body:chest()
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				local knee = base * V(o * (hipOut * 1.35), 0.56 * hipUp, -0.62 * k)
				body:hand(which, (chest * V(o * (wide + 0.42 * k), -1.72 * k, -0.25 * k)):Lerp(knee, bent), base:VectorToWorldSpace(V(o, 0, 0.35)), (-UP):Lerp(base:VectorToWorldSpace(V(-o * 0.25, -0.75, -0.6)).Unit, bent).Unit, base:VectorToWorldSpace(V(-o * 0.3, -0.5, 0.8)).Unit, 1)
				body:shape(which, nil)
			end
			SceneFigure.face(m.face, if breath > 0 then "blow" else "inhale", "grit", 0.35)
			m.eye, m.aim = base * V(-8.8, 5.4, -3.6), base * V(0, 3.0 * k, 0)
			if m.own then
				look(0, 0)
			end
			return
		end

		local down = ease(0.02, KNEES, t) * (1 - ease(RISES, STOOD, t))
		local lifted = ease(0.34, UPS, t) * (1 - ease(SLAM - 0.20, SLAM, t))
		local struck = clamp01((t - (SLAM - 0.20)) / 0.20) ^ 2
		local open = ease(SCREAM - 0.10, SCREAM + 0.14, t) * (1 - ease(SPENT - 0.10, SPENT + 0.35, t))
		local low = struck * (1 - open) * (1 - ease(TIES - 0.1, TIES + 0.25, t)) -- (bent down over the fist)
		local tie = ease(TIES, TIES + 0.28, t) * (1 - ease(STOOD - 0.10, STOOD + 0.12, t))
		local shiver = 1.3 * open + 0.5 * lifted
		body:hips(V(0, -0.47 * hipUp * down, 0.10 * hipUp * low), mix(mix(8 * down, 46, low), -8, open), 0, 0)
		body:spine(V(mix(mix(-10 * down, -26, low), 9, open) + shiver * math.sin(t * 53) + 8 * lifted, 0, shiver * 0.7 * math.sin(t * 41)),
			V(mix(mix(-30 * down, -26, low), 9, open) * (1 - tie) - 10 * tie * (1 - ease(STOOD - 0.2, STOOD, t)) + 6 * lifted, 0, 0))
		-- both knees on the floor, the feet behind; one foot after the other to get up
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local mine = ease(0.02, KNEES, t) * (1 - ease(if o < 0 then RISES - 0.12 else RISES + 0.12, if o < 0 then RISES + 0.22 else STOOD, t))
			body:foot(which, floor * V(o * hipOut * mix(1.35, 1.25, mine), 0, 0.46 * hipUp * mine), 0.30 * k * math.sin(math.pi * mine) * (if t > RISES - 0.2 then 1 else 0), 9, 74 * mine)
		end
		local chest: CFrame = body:chest()
		local bomb = ease(STOOD + 0.02, STOOD + 0.24, t)
		local thrown = clamp01((t - (THROWS - 0.16)) / 0.16) ^ 2
		for _, which in ipairs({ "Right", "Left" }) do
			local o = if which == "Right" then 1 else -1
			local hung = chest * V(o * (wide + 0.50 * k), -1.62 * k, -0.40 * k)
			local high = chest * V(o * (wide + 0.35 * k), 2.65 * k, -0.25 * k)
			local by = chest * V(o * (wide + 1.4 * k), 0.5 * k, -0.9 * k)
			local onFloor = floor * V(o * wide * 0.75, 0.30 * k, -0.72 * hipUp)
			local spot = hung
			if which == "Right" then
				spot = hung:Lerp(by, lifted):Lerp(by:Lerp(high, lifted), lifted)
			end
			spot = spot:Lerp(onFloor, struck)
			local flung = chest * V(o * (wide + 1.10 * k), -1.25 * k, 0.10 * k)
			spot = spot:Lerp(flung, open)
			if t > SPENT then
				spot = flung:Lerp(hung, ease(SPENT - 0.10, SPENT + 0.35, t))
			end
			local fingers = floor:VectorToWorldSpace(V(-o * 0.1, -1, -0.2)).Unit
			if which == "Right" then
				fingers = fingers:Lerp(floor:VectorToWorldSpace(V(0, 0.3, -1)).Unit, math.sin(lifted * math.pi / 2)):Lerp(UP, lifted ^ 2).Unit
				-- the smoke bomb: up beside the ear, and down at the feet
				if bomb > 0 then
					local ear = chest * V(wide + 0.55 * k, 1.5 * k, 0.1 * k)
					spot = spot:Lerp(ear, bomb):Lerp(chest * V(wide * 0.5, -1.1 * k, -1.6 * k), thrown)
					fingers = fingers:Lerp(UP, bomb * 0.95):Lerp(floor:VectorToWorldSpace(V(0, -1, -0.5)).Unit, thrown).Unit
				end
			end
			body:hand(which, spot, floor:VectorToWorldSpace(V(o * 0.9, -0.05, 0.45)), fingers, floor:VectorToWorldSpace(V(-o, 0, 0.1)).Unit, 1)
			body:shape(which, if tie > 0.2 then nil else "Fist")
		end
		if tie > 0 then
			SenpuKit.tie(body, ease(PULLS - 0.14, PULLS, t), tie)
		end
		if t < SCREAM - 0.1 then
			SceneFigure.face(m.face, "worried", "grit", ease(0.2, 0.6, t))
		elseif t < SPENT then
			SceneFigure.face(m.face, "grit", "scream", open)
		else
			SceneFigure.face(m.face, "worried", "grit", ease(PULLS - 0.2, PULLS + 0.1, t))
		end

		m.once("knees", t >= KNEES - 0.05, function()
			m.dust(floor.Position, 14)
			SceneCamera.shake(0.6, 0.4, floor.Position)
		end)
		m.once("slam", t >= SLAM, function()
			m.dust(floor * V(0, 0, -0.7 * hipUp), 55)
			SceneCamera.shake(1.6, 0.9, floor.Position)
		end)
		m.once("pull", t >= PULLS, function()
			SceneCamera.shake(0.45, 0.25, floor.Position)
		end)
		m.once("bomb", t >= THROWS, function()
			Puff.burst(floor.Position + UP * 1.5 * k, 8 * k, 0.8)
			Puff.burst(floor.Position + UP * 4.5 * k, 9 * k, 0)
			SceneCamera.shake(0.9, 0.5, floor.Position)
		end)
		SceneCamera.rumble(0.10 * lifted + 0.55 * open, floor.Position)
		if m.own then
			look(0.75 * ease(0, 0.6, t) * (1 - ease(TIES, PULLS, t)), 0.30 * ease(PULLS - 0.05, PULLS + 0.1, t) * (1 - ease(STOOD, THROWS, t)))
		end
		-- the shot: closer all the time into the scream, then back up with them
		local n = ease(0, SPENT, t)
		local away = ease(TIES, STOOD, t)
		local start = SenpuLeaves.rageView(floor, k, side)
		m.eye = start:Lerp(floor * V(side * 2.6 * k, 1.5 * k, -5.9 * k), n):Lerp(floor * V(side * 3.0 * k, 3.2 * k, -8.0 * k), away)
		m.aim = floor * V(0, mix(mix(mix(3.6, 2.0, ease(0, KNEES, t)), 2.7, ease(SCREAM - 0.1, SCREAM + 0.6, t)), 3.7, away) * k, -0.15 * hipUp * (1 - away))
		if goesOn and t < 0.5 then
			local on = ease(0, 0.5, t)
			m.eye, m.aim, m.lens = from.Position:Lerp(m.eye, on), aimFrom:Lerp(m.aim, on), mix(fromLens, SenpuLeaves.RageLens, on)
		else
			m.lens = SenpuLeaves.RageLens
		end
	end
	local scene = m.finish(step)
	local clean = scene.clean
	scene.clean = function()
		lookOff()
		clean()
	end
	return scene
end

-- The bar back in the rack, and out from under it (StationAnimationConfig.QuickReracks): their own animation goes on underneath.
function SenpuLeaves.PuffRack(context: any): any
	local body, figure = context.body, context.figure
	local k: number = context.size
	local way = StationAnimationConfig.QuickReracks.PuffIn[tostring(figure:GetAttribute("ActedRack"))]
	local steps = if way then way.steps else {}
	local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
	local hider = ShadowKit.hider(figure)
	local once = SenpuKit.onces()
	local function step(t: number, _: number, _: number)
		local here = if hips then hips.Position else body:floor().Position + UP * 3 * k
		local gone, withBar = false, false
		for i, one in ipairs(steps) do
			local on = one.off + StationAnimationConfig.QuickGapSeconds
			local size = (if one.bar then 10 else 7.5) * k
			if t >= one.off + 0.04 and t < on then
				gone, withBar = true, one.bar == true
			end
			once("off" .. i, t >= one.off, function()
				Puff.burst(here, size, 0.7)
			end)
			once("on" .. i, t >= on, function()
				Puff.burst(here, size, 0.5)
				SceneCamera.shake(if one.bar then 1.0 else 0.5, 0.5, here)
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

return SenpuLeaves
