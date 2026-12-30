--!strict
--[[
	SenpuKit
	Client / Meet

	THE CREW of the Gold Gale set (References/Haruki Senpu (Naruto) Study.md; user 2026-12-24: "when it's the person with the
	Naruto set going, the loaders poof and gets replaced with the clones"): three copies of the lifter, on this player's screen
	only. One crew per lifter serves every scene of theirs (SenpuWalk, SenpuMoves, SenpuFail, SenpuLeaves):

		act      a scene poses them, frame by frame (World/ActingBody)
		spot     they do what the platform's own three spotters do, in their places (Meet/MeetSpotterAnimator), who are out of
		         sight meanwhile: the spotters come back in the same smoke as their copy goes

	Also here: the kneeling landing, the run with the arms behind, the plates they carry, the ball of wind, and the hall's look.

	PERFORMANCE: three more dressed figures near one platform while such a lifter is up, without their glow, smoke, lights and
	most shadows; made one at a time, and thrown away 45 seconds after their last use.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local ActingBody = require(WorldFolder:WaitForChild("ActingBody"))
local Puff = require(WorldFolder:WaitForChild("Puff"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))
local MeetSpotterAnimator = require(script.Parent:WaitForChild("MeetSpotterAnimator"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local rgb = Color3.fromRGB

local AWAY = V(0, 600, 0) -- (where a copy is while nobody sees it)
local KEEP_SECONDS = 45
local SPOTTER_TAG = "MeetSpotter"
local SHADOWS = { UpperTorso = true, LowerTorso = true, LeftUpperLeg = true, RightUpperLeg = true, LeftLowerLeg = true, RightLowerLeg = true }

local SenpuKit = {}

export type Clone = { figure: any, model: Model, body: any, shown: boolean, floor: CFrame, phase: number, away: Vector3, face: any, spotter: Model?, open: { [string]: boolean },
	moving: boolean, fast: number, deep: number, reach: { [string]: number } }
export type Crew = { owner: Model, folder: Folder, clones: { Clone }, mode: string, used: number, posted: boolean, gone: boolean, hidden: { [Model]: { [any]: number } }, heard: RBXScriptConnection? }

local crews: { [Model]: Crew } = {}
local watch: (Crew) -> ()

-- ---------------------------------------------------------------- the copies

local function makeClone(crew: Crew): Clone?
	local owner = crew.owner
	local figure = SceneFigure.copy(owner, 1, crew.folder)
	local tucked = owner:GetAttribute("OutfitTucked") == true
	for _, d in ipairs(figure.model:GetDescendants()) do
		for _, tag in ipairs(CollectionService:GetTags(d)) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Trail") or (tucked and d:IsA("BasePart") and d:GetAttribute("Tuck") == true) then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.LocalTransparencyModifier = 0
			d.CastShadow = SHADOWS[d.Name] == true
		elseif d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	for name in pairs(figure.model:GetAttributes()) do
		if string.sub(name, 1, 5) == "Acted" or string.sub(name, 1, 4) == "Meet" then
			figure.model:SetAttribute(name, nil)
		end
	end
	figure.model.Name = "SenpuCopy"
	-- (whatever its hands held as it was made: open hands now)
	local shapes = figure.model:FindFirstChild("HandShapes")
	for _, shape in ipairs(if shapes then shapes:GetChildren() else {}) do
		if shape:IsA("BasePart") then
			shape.Transparency = 1
		end
	end
	local body = ActingBody.new(figure.model)
	if body == nil then
		figure.model:Destroy()
		return nil
	end
	local clone: Clone = { figure = figure, model = figure.model, body = body, shown = false, floor = CFrame.identity, phase = 0,
		away = owner:GetPivot().Position + AWAY + V(#crew.clones * 14, 0, 0), face = figure, spotter = nil, open = {},
		moving = false, fast = 0, deep = 0, reach = {} }
	SenpuKit.hands(clone, true, true)
	SenpuKit.place(clone, CFrame.new(clone.away))
	return clone
end

-- Its hands: open, or shut to fists.
function SenpuKit.hands(clone: Clone, left: boolean, right: boolean)
	local shapes = clone.model:FindFirstChild("HandShapes")
	for side, open in pairs({ Left = left, Right = right }) do
		if clone.open[side] ~= open then
			clone.open[side] = open
			local shape = shapes and shapes:FindFirstChild("Open_" .. side)
			local hand = clone.model:FindFirstChild(side .. "Hand")
			if shape and shape:IsA("BasePart") and hand and hand:IsA("BasePart") then
				hand.Transparency, shape.Transparency = if open then 1 else 0, if open then 0 else 1
			end
		end
	end
end

-- The copy stands on `floor`, facing the way it looks (`up` studs over it).
function SenpuKit.place(clone: Clone, floor: CFrame, up: number?)
	clone.floor = floor
	local root: BasePart = clone.figure.root
	local goal = floor * CFrame.new(0, clone.body.sole + (up or 0), 0)
	clone.model:PivotTo(goal * root.CFrame:ToObjectSpace(clone.model:GetPivot()))
end

-- The crew of `owner`, made if need be; its copies come one by one in the frames after (clones[1..3] may still be nil).
function SenpuKit.crew(owner: Model): Crew
	local known = crews[owner]
	if known and not known.gone then
		known.used = os.clock()
		return known
	end
	local folder = Instance.new("Folder")
	folder.Name = "SenpuCrew"
	folder.Parent = Workspace
	local crew: Crew = { owner = owner, folder = folder, clones = {}, mode = "act", used = os.clock(), posted = false, gone = false, hidden = {}, heard = nil }
	crews[owner] = crew
	watch(crew)
	task.spawn(function()
		for i = 1, 3 do
			if crew.gone or owner.Parent == nil then
				return
			end
			local ok, made = pcall(makeClone, crew)
			if not ok then
				warn("[SenpuKit] no copy: " .. tostring(made))
				return
			end
			crew.clones[i] = made :: any
			task.wait(0.12)
		end
	end)
	return crew
end

function SenpuKit.has(owner: Model): Crew?
	local crew = crews[owner]
	return if crew and not crew.gone and crew.mode == "spot" then crew else nil
end

-- A copy steps out of a puff at `floor` (`big`: the cloud's size, 1 as tall as they are, 0 none).
function SenpuKit.show(clone: Clone?, floor: CFrame, loud: number?, big: number?)
	if clone == nil then
		return
	end
	clone.shown = true
	SenpuKit.place(clone, floor)
	if big ~= 0 then
		Puff.burst(floor.Position + UP * 3 * clone.body.tall, 7.5 * clone.body.tall * (big or 1), loud or 0)
	end
end

-- A copy goes up in smoke where it is.
function SenpuKit.burst(clone: Clone?, loud: number?, big: number?)
	if clone == nil or not clone.shown then
		return
	end
	clone.shown = false
	Puff.burst(clone.body:chest().Position, 7.5 * clone.body.tall * (big or 1), loud or 0)
	SenpuKit.place(clone, CFrame.new(clone.away))
end

-- Before a frame's pose of a copy.
function SenpuKit.begin(clone: Clone, floor: CFrame, up: number?)
	SenpuKit.place(clone, floor, up)
	clone.body:begin(false)
end

-- ---------------------------------------------------------------- the platform's spotters, out of sight

-- The spotters of ONE platform, left, right, back: `rack`'s, or those of the rack nearest to `at`. (Several platforms stand side
-- by side: taken from all of them, a copy stood in for the neighbour's loader and their own back spotter stayed, user 2026-12-25.)
function SenpuKit.spottersNear(at: Vector3, studs: number, rack: Instance?): { Model }
	local found: { Model } = {}
	local near: { [Model]: Instance } = {}
	local least = math.huge
	local wanted = rack
	for _, one in ipairs(CollectionService:GetTagged(SPOTTER_TAG)) do
		if one:IsA("Model") and one:IsDescendantOf(Workspace) and (one:GetPivot().Position - at).Magnitude < studs then
			local link = one:FindFirstChild("SpotterRack")
			local its = if link and link:IsA("ObjectValue") then link.Value else nil
			if its then
				near[one] = its
				local floor = one:GetAttribute("SpotterFloor")
				local far = ((if typeof(floor) == "CFrame" then floor.Position else one:GetPivot().Position) - at).Magnitude
				if rack == nil and far < least then
					wanted, least = its, far
				end
			end
		end
	end
	for one, its in pairs(near) do
		if its == wanted then
			table.insert(found, one)
		end
	end
	local order = { Left = 1, Right = 2, Back = 3 } :: { [any]: number }
	table.sort(found, function(a, b)
		return (order[a:GetAttribute("Role")] or 4) < (order[b:GetAttribute("Role")] or 4)
	end)
	return found
end

-- (by their Transparency, not the modifier: the cutscenes' own clearing of the stage puts modifiers back)
local function hideSpotter(crew: Crew, spotter: Model)
	local was = crew.hidden[spotter]
	if was == nil then
		was = {}
		crew.hidden[spotter] = was :: any
	end
	for _, d in ipairs(spotter:GetDescendants()) do
		if (d:IsA("BasePart") or d:IsA("Decal")) and (was :: any)[d] == nil then
			(was :: any)[d] = d.Transparency
			d.Transparency = 1
		end
	end
end

local function seeSpotter(crew: Crew, spotter: Model)
	local was = crew.hidden[spotter]
	if was then
		crew.hidden[spotter] = nil
		for d, before in pairs(was) do
			d.Transparency = before
		end
	end
end

-- (the same for another set's men: client Meet/QueenKit; `crew` only needs its `hidden`)
SenpuKit.hideSpotter, SenpuKit.seeSpotter = hideSpotter, seeSpotter

-- The loader goes up in smoke and `clone` stands there.
function SenpuKit.takeOver(crew: Crew, index: number, spotter: Model, loud: number?)
	local clone = crew.clones[index]
	if clone == nil then
		return
	end
	clone.spotter = spotter
	hideSpotter(crew, spotter)
	local root, feet = MeetSpotterAnimator.standing(spotter)
	local at = root or spotter:GetPivot()
	local look = V(at.LookVector.X, 0, at.LookVector.Z)
	SenpuKit.show(clone, CFrame.lookAlong(V(at.X, if root then feet else at.Y - 3, at.Z), if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis), loud)
end

-- The copy goes, and the loader it stood in for is back in the same smoke.
function SenpuKit.handBack(crew: Crew, index: number, loud: number?)
	local clone = crew.clones[index]
	if clone then
		SenpuKit.burst(clone, loud)
		if clone.spotter then
			seeSpotter(crew, clone.spotter)
			clone.spotter = nil
		end
	end
end

-- Everything back as it was, and the crew thrown away.
function SenpuKit.dismiss(crew: Crew, loud: number?)
	if crew.gone then
		return
	end
	for i = 1, 3 do
		SenpuKit.handBack(crew, i, if i == 1 then loud else 0)
	end
	for spotter in pairs(table.clone(crew.hidden)) do
		seeSpotter(crew, spotter)
	end
	crew.gone = true
	if crew.heard then
		crew.heard:Disconnect()
	end
	if crews[crew.owner] == crew then
		crews[crew.owner] = nil
	end
	crew.folder:Destroy()
end

-- ---------------------------------------------------------------- how a body moves (the lifter's or a copy's)

-- An arm hanging at the side, swung `swing` studs forward.
function SenpuKit.hang(body: any, side: string, swing: number, share: number?)
	local out = if side == "Right" then 1 else -1
	local k: number = body.tall
	local chest: CFrame = body:chest()
	body:hand(side, chest * V(out * (body.shoulderOut + 0.42 * k), -1.72 * k, -0.25 * k - swing), chest:VectorToWorldSpace(V(out * 0.8, 0, 0.6)),
		(-UP + chest.LookVector * 0.2).Unit, chest:VectorToWorldSpace(V(-out, 0, 0)), share or 1)
end

--[[
	Running on `floor` (the copy is already there): `phase` counts strides, `fast` 0..1. The arms go back behind, the chest low
	and forward: a ninja's run. Give `arms` = false when the hands carry something. `deep`: studs down in the knees on top of it.
]]
function SenpuKit.run(body: any, floor: CFrame, phase: number, fast: number, arms: boolean?, deep: number?)
	local k: number = body.tall
	local reach = 1.9 * k * fast
	local bob = math.abs(math.sin(phase * math.pi * 2))
	local low = deep or 0
	local bent = clamp01(low / k)
	body:hips(V(0, (-0.30 + 0.16 * bob) * k * fast - low, 0.10 * low), 20 * fast + 14 * bent, 0, 0)
	body:spine(V(-16 * fast - 8 * bent, 0, 0), V(30 * fast + 14 * bent, 0, 0))
	for _, side in ipairs({ "Left", "Right" }) do
		local out = if side == "Right" then 1 else -1
		local p = (phase + (if side == "Left" then 0 else 0.5)) % 1
		local z, lift, tip
		if p < 0.42 then
			z, lift, tip = mix(-0.5, 0.5, p / 0.42) * reach, 0, 40 * clamp01((p - 0.24) / 0.18) * fast
		else
			local u = (p - 0.42) / 0.58
			z, lift, tip = mix(0.5, -0.5, u * u * (3 - 2 * u)) * reach, math.sin(math.pi * u) * 0.95 * k * fast, 55 * (1 - u) * fast
		end
		body:foot(side, floor * V(out * body.hipOut * mix(if deep then 1.35 else 1.1, 0.8, fast), 0, z), lift, if deep then mix(14, 5, fast) else 5, tip)
		if arms ~= false then
			local chest: CFrame = body:chest()
			local wave = 0.12 * math.sin(phase * 12.5 + out)
			body:hand(side, chest * V(out * (body.shoulderOut + 0.45 * k), (-0.75 + wave) * k, 1.55 * k), chest:VectorToWorldSpace(V(out * 0.6, 0.3, 0.6)),
				chest:VectorToWorldSpace(V(0, -0.15, 1)).Unit, chest:VectorToWorldSpace(V(-out * 0.3, 1, 0)).Unit, fast)
		end
	end
end
SenpuKit.StridePerCycle = 1.9 / 0.42 -- (studs a full cycle of the run covers, at size 1)

--[[
	Down on one knee with the right fist on the floor (`down` 1), or standing (0). `head` 0 hanging, 1 up at whoever is in front.
	`palm`: an open hand on the floor in place of the fist.
]]
function SenpuKit.kneel(body: any, floor: CFrame, down: number, head: number, sway: number?, palm: boolean?)
	local k: number = body.tall
	local hipUp: number, hipOut: number, wide: number = body.hip, body.hipOut, body.shoulderOut
	body:hips(V(0, -0.45 * hipUp * down - 0.03 * k, 0), 40 * down, 0, sway or 0)
	body:spine(V(-14 * down, 0, 0), V(mix(-34, 42, head) * down, 0, 0))
	body:foot("Left", floor * V(-hipOut * 1.15, 0, -0.50 * hipUp * down), 0, 10, 0)
	body:foot("Right", floor * V(hipOut * 1.15, 0, 0.40 * hipUp * down), 0, 10, 62 * down)
	local chest: CFrame = body:chest()
	for _, side in ipairs({ "Right", "Left" }) do
		local out = if side == "Right" then 1 else -1
		local hung = chest * V(out * (wide + 0.42 * k), -1.72 * k, -0.30 * k)
		-- (the left hand flung out behind for balance)
		local low = if side == "Right" then floor * V(wide * 0.75, (if palm then 0.16 else 0.30) * k, -0.56 * hipUp) else chest * V(-(wide + 1.25 * k), 0.15 * k, 1.05 * k)
		local fingers = if side == "Right" then floor:VectorToWorldSpace(if palm then V(0, -0.12, -1) else V(-0.1, -1, 0)).Unit else chest:VectorToWorldSpace(V(-0.75, 0.1, 0.65)).Unit
		local faces = if side == "Right" then floor:VectorToWorldSpace(if palm then V(0, -1, 0.12) else V(-1, 0, 0.2)).Unit else -UP
		body:hand(side, hung:Lerp(low, down), floor:VectorToWorldSpace(V(out * 0.8, -0.1, 0.5)), (-UP):Lerp(fingers, down).Unit, chest:VectorToWorldSpace(V(-out, 0, 0)):Lerp(faces, down).Unit, 1)
	end
end

-- The whole posed body up (or down) by `studs`: after everything else is posed.
-- From one part of a scene into the next without a jump: call it last, every picture, with the name of the part. For the first
-- `seconds` of a new one the joints come over from where the last one left them.
function SenpuKit.glide(body: any): (any, number) -> ()
	local part: any, began = nil, 0
	local last: { [Instance]: CFrame }, from: { [Instance]: CFrame } = {}, {}
	return function(now: any, seconds: number)
		if now ~= part then
			if part ~= nil then
				from, began = table.clone(last), os.clock()
			end
			part = now
		end
		local share = 1 - clamp01((os.clock() - began) / seconds)
		share = share * share * (3 - 2 * share)
		for _, joint in pairs(body.joints) do
			local was = from[joint]
			if was and share > 0 then
				joint.Transform = joint.Transform:Lerp(was, share)
			end
			last[joint] = joint.Transform
		end
	end
end

function SenpuKit.lift(body: any, studs: number)
	if studs ~= 0 then
		local joint = body.joints.Root
		joint.Transform = CFrame.new(body.root.CFrame:VectorToObjectSpace(UP * studs)) * joint.Transform
	end
end

-- Both hands at the headband's knot, pulling it tight (`pull` 0..1).
function SenpuKit.tie(body: any, pull: number, share: number)
	local head: CFrame = body:head()
	local k: number = body.tall
	for _, side in ipairs({ "Left", "Right" }) do
		local out = if side == "Right" then 1 else -1
		body:hand(side, head * V(out * (0.42 + 0.75 * pull) * k, (0.34 + 0.06 * pull) * k, (1.02 + 0.16 * pull) * k), head:VectorToWorldSpace(V(out, 0.45, 0.1)),
			head:VectorToWorldSpace(V(-out * 0.8, 0.35, 0.45)).Unit, head:VectorToWorldSpace(V(-out * 0.3, 0, -1)).Unit, share)
	end
end

-- The headband's tails fly: `wind` 0 hang still, 1 a gale. Call `rest` at the end.
function SenpuKit.tails(figure: Model): ((number, number) -> (), () -> ())
	local piece = figure:FindFirstChild("WhirlBand_Tails", true)
	local weld = if piece then piece:FindFirstChildOfClass("Weld") else nil
	local rest = if weld then weld.C0 else CFrame.identity
	return function(t: number, wind: number)
		if weld then
			weld.C0 = rest * CFrame.Angles(math.rad((9 * math.sin(t * 13) + 10) * wind), math.rad(11 * math.sin(t * 9 + 0.8) * wind), math.rad(7 * math.sin(t * 15 + 1.9) * wind))
		end
	end, function()
		if weld and weld.Parent then
			weld.C0 = rest
		end
	end
end

-- ---------------------------------------------------------------- the crew at the bar

local function follow(clone: Clone, dt: number)
	local spotter = clone.spotter
	if spotter == nil or not clone.shown then
		return
	end
	local root, feet, drop, walking = MeetSpotterAnimator.standing(spotter)
	if root == nil then
		return
	end
	local body, k = clone.body, clone.body.tall
	local look = V(root.LookVector.X, 0, root.LookVector.Z).Unit
	local goal = V(root.X, feet, root.Z)
	local from = clone.floor.Position
	local way = V(goal.X - from.X, 0, goal.Z - from.Z)
	local far = way.Magnitude
	if far > 14 then
		SenpuKit.place(clone, CFrame.lookAlong(goal, look)) -- (another lift's place: no run through the rack)
		far = 0
	end
	local most = 11 * dt
	-- (once they go they go all the way, and the run comes and goes over a moment: with one limit for both they snapped between
	-- running and standing six times a second, "a lot of stuttering", user 2026-12-29)
	clone.moving = far > (if clone.moving or walking then 0.05 else 0.5)
	local deep = math.min(drop * k, 0.42 * body.hip)
	clone.deep += (deep - clone.deep) * math.min(1, dt * 14)
	deep = clone.deep
	local goes = if clone.moving then clamp01(math.min(most, far) / math.max(dt, 1e-3) / 9) else 0
	clone.fast += (goes - clone.fast) * math.min(1, dt * 9)
	local fast = clone.fast
	if clone.moving then
		local step = math.min(most, far)
		local at = from + way.Unit * step
		clone.phase += step / (SenpuKit.StridePerCycle * k * 0.8)
		local facing = clone.floor.LookVector:Lerp(way.Unit, math.min(1, dt * 12))
		local floor = CFrame.lookAlong(V(at.X, mix(from.Y, goal.Y, math.min(1, dt * 10)), at.Z), V(facing.X, 0, facing.Z).Unit)
		clone.floor = floor
	else
		local facing = clone.floor.LookVector:Lerp(look, math.min(1, dt * 10))
		clone.floor = CFrame.lookAlong(from:Lerp(goal, math.min(1, dt * 10)), V(facing.X, 0, facing.Z).Unit)
		clone.phase += fast * dt * 2
	end
	local floor = clone.floor
	SenpuKit.begin(clone, floor)
	SenpuKit.hands(clone, true, true)
	-- (the run's share of it, and for the rest as deep as the loader, by their own build)
	local still = 1 - fast
	SenpuKit.run(body, floor, clone.phase, fast, false, deep * still)
	local chest: CFrame = body:chest()
	for _, side in ipairs({ "Left", "Right" }) do
		local hand = spotter:FindFirstChild(side .. "Hand")
		local out = if side == "Right" then 1 else -1
		local ready = hand ~= nil and hand:IsA("BasePart") and (hand.Position - V(root.X, hand.Position.Y, root.Z)):Dot(look) > 0.7
		local reach = clone.reach[side] or 0
		reach += math.clamp((if ready then 1 else 0) - reach, -dt * 5, dt * 5)
		clone.reach[side] = reach
		-- hanging, or back behind them in the run; from there out to the bar
		local spot = (chest * V(out * (body.shoulderOut + 0.42 * k), -1.72 * k, -0.35 * k)):Lerp(chest * V(out * (body.shoulderOut + 0.45 * k), -0.75 * k, 1.55 * k), fast)
		local elbow = chest:VectorToWorldSpace(V(out * 0.7, 0.3 * fast, 0.6))
		local fingers = (-UP + chest.LookVector * 0.2).Unit:Lerp(chest:VectorToWorldSpace(V(0, -0.15, 1)).Unit, fast)
		local palm = chest:VectorToWorldSpace(V(-out, 0, 0)):Lerp(chest:VectorToWorldSpace(V(-out * 0.3, 1, 0)).Unit, fast)
		local share = reach * still
		if share > 0 and hand then
			spot = spot:Lerp((hand :: BasePart).Position, share)
			elbow = elbow:Lerp(floor:VectorToWorldSpace(V(out * 0.7, -0.6, 0.3)), share)
			fingers = fingers:Lerp(floor:VectorToWorldSpace(V(-out * 0.25, 0.10, -1)).Unit, share)
			palm = palm:Lerp(floor:VectorToWorldSpace(V(-out * 0.5, 1, 0)).Unit, share)
		end
		body:hand(side, spot, elbow, fingers.Unit, palm.Unit, 1)
	end
	SceneFigure.face(clone.face, "calm", "grit", 0.8)
end

-- The crew's own loop: the copies at their posts, and the end of a crew nobody uses any more.
function watch(crew: Crew)
	local since = 0
	crew.heard = RunService.PreSimulation:Connect(function(dt: number)
		if crew.owner.Parent == nil then
			SenpuKit.dismiss(crew, 0)
			return
		end
		if crew.mode ~= "spot" then
			if os.clock() - crew.used > KEEP_SECONDS then
				SenpuKit.dismiss(crew, 0)
			end
			return
		end
		since += dt
		local again = since > 0.25
		if again then
			since = 0
		end
		local anyone, aside = false, false
		for _, clone in pairs(crew.clones) do
			local spotter = clone.spotter
			if spotter and clone.shown then
				anyone = true
				if not spotter:IsDescendantOf(Workspace) then
					SenpuKit.dismiss(crew, 0)
					return
				end
				if again then
					hideSpotter(crew, spotter)
				end
				aside = aside or MeetSpotterAnimator.isAside(spotter)
				follow(clone, math.min(dt, 0.1))
			end
		end
		-- (at the bar once; then they are sent off to make way: the lift is over. A scene of the set's own takes them on
		--  before this shows; any other celebration has the platform's own people back)
		if anyone and not aside then
			crew.posted, crew.used = true, os.clock()
		elseif not anyone or (crew.posted and os.clock() - crew.used > 0.6) or os.clock() - crew.used > KEEP_SECONDS then
			SenpuKit.dismiss(crew, if anyone then 0.5 else 0)
		end
	end)
end

-- From now on the copies spot (whoever has no spotter to stand in for goes up in smoke).
function SenpuKit.spot(crew: Crew)
	if crew.gone or crew.mode == "spot" then
		return
	end
	crew.mode, crew.posted, crew.used = "spot", false, os.clock()
	for _, clone in pairs(crew.clones) do
		if clone.spotter == nil then
			SenpuKit.burst(clone, 0)
		end
	end
end

-- A scene poses the copies itself from now on.
function SenpuKit.act(crew: Crew)
	crew.mode, crew.used = "act", os.clock()
end

-- ---------------------------------------------------------------- the plates

export type Load = { side: number, middle: number, radius: number, items: { { real: BasePart, copy: BasePart, offset: CFrame } }, on: boolean }

-- The bar's frame, and its plates and collars in three loads: the left without its last piece, the right, the left's last.
function SenpuKit.loads(barbell: Instance, folder: Instance): (CFrame?, { Load })
	local frame: CFrame? = nil
	local sides: { [number]: { { real: BasePart, offset: CFrame } } } = { [-1] = {}, [1] = {} }
	for _, part in ipairs(barbell:GetChildren()) do
		if part:IsA("BasePart") then
			local offset = nil :: CFrame?
			for name, value in pairs(part:GetAttributes()) do
				if typeof(value) == "CFrame" and string.find(name, "Offset") then
					offset = value
				end
			end
			if offset then
				if part.Name == "Bar_Shaft" then
					frame = part.CFrame * offset:Inverse()
				elseif string.sub(part.Name, 1, 5) == "Plate" or part.Name == "Collar_Lock" then
					table.insert(sides[if offset.X < 0 then -1 else 1], { real = part, offset = offset })
				end
			end
		end
	end
	local function load(side: number, list: { { real: BasePart, offset: CFrame } }): Load
		local items, sum, radius = {}, 0, 0.35
		for _, one in ipairs(list) do
			local copy = one.real:Clone()
			copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
			copy.LocalTransparencyModifier = 1
			copy.Parent = folder
			one.real.LocalTransparencyModifier = 1
			table.insert(items, { real = one.real, copy = copy, offset = one.offset })
			sum += one.offset.X
			radius = math.max(radius, one.real.Size.Y / 2)
		end
		return { side = side, middle = if #list > 0 then sum / #list else side * 5, radius = radius, items = items, on = false }
	end
	for _, side in ipairs({ -1, 1 }) do
		table.sort(sides[side], function(a, b)
			return math.abs(a.offset.X) < math.abs(b.offset.X)
		end)
	end
	local last = {}
	if #sides[-1] > 1 then
		table.insert(last, table.remove(sides[-1]) :: any)
		if #sides[-1] > 1 and last[1].real.Name == "Collar_Lock" then
			table.insert(last, table.remove(sides[-1]) :: any)
		end
	end
	return frame, { load(-1, sides[-1]), load(1, sides[1]), load(-1, last) }
end

-- A load in the hands: its middle at `at`, the bar's own direction along `facing` (the way its carrier looks).
function SenpuKit.carry(load: Load, at: Vector3, facing: Vector3)
	if load.on then
		return
	end
	local x = facing * -load.side
	local z = x:Cross(UP).Unit
	local frame = CFrame.fromMatrix(at, x, z:Cross(x).Unit, z)
	for _, item in ipairs(load.items) do
		item.copy.LocalTransparencyModifier = 0
		item.copy.CFrame = frame * CFrame.new(-load.middle, 0, 0) * item.offset
	end
end

-- On the bar, for good (also called for every load at the end of a scene, whatever became of it).
function SenpuKit.slam(load: Load)
	load.on = true
	for _, item in ipairs(load.items) do
		item.real.LocalTransparencyModifier = 0
		item.copy.LocalTransparencyModifier = 1
	end
end

-- ---------------------------------------------------------------- the ball of wind

export type Ball = { set: (Vector3, number, number, number) -> () }
-- `set(at, radius, t, share)`: a bright heart in two nests of thin wind lines turning against each other.
function SenpuKit.ball(context: any): Ball
	local model: Model? = context.prop("GaleBall", 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	local spot = Tools.spot(context.folder, "BallLight")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(120, 200, 255), 14, 0, false
	light.Parent = spot
	-- (the blue of it: a clear ball round the bright heart)
	local shell = Instance.new("Part")
	shell.Name, shell.Shape, shell.Material, shell.Color = "BallShell", Enum.PartType.Ball, Enum.Material.Neon, rgb(58, 142, 255)
	shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow = true, false, false, false, false
	shell.Transparency = 1
	shell.Parent = context.folder
	if model then
		Tools.see(model, 0)
	end
	local seen = 0
	return {
		set = function(at, radius, t, share)
			shell.Transparency = 1 - 0.62 * share
			shell.Size, shell.CFrame = Vector3.one * 1.72 * radius * (1 + 0.02 * math.sin(t * 37)), CFrame.new(at)
			spot.CFrame = CFrame.new(at)
			light.Brightness, light.Range = 3.2 * share, math.clamp(8 + radius * 5, 8, 34)
			if share > 0 then
				for _, piece in ipairs(pieces) do
					local name = piece.part.Name
					local turn, big = CFrame.Angles(0, t * 9, t * 2.1), 0.66 + 0.04 * math.sin(t * 31)
					if string.find(name, "Inner") then
						turn = CFrame.Angles(t * 13, t * -11, 0)
					elseif string.find(name, "Outer") then
						turn, big = CFrame.Angles(t * -5, t * 17, t * 6), 1 + 0.05 * math.sin(t * 23)
					end
					piece.part.Size = piece.size * radius * big
					piece.part.CFrame = CFrame.new(at) * turn * (piece.at.Rotation + piece.at.Position * radius * big)
				end
			end
			if share ~= seen then
				seen = share
				Tools.see(model, share)
			end
		end,
	}
end

-- One of the set's thin-line models (the dome, the coil, the whirl on the floor): `set(foot, scale, share)`.
function SenpuKit.lines(context: any, name: string): (CFrame, Vector3, number) -> ()
	local model: Model? = context.prop(name, 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	Tools.see(model, 0)
	local seen = 0
	return function(foot, scale, share)
		if share > 0 then
			DrumKit.scaled(pieces, foot, scale)
		end
		if share ~= seen then
			seen = share
			Tools.see(model, share)
		end
	end
end

-- ---------------------------------------------------------------- the gold on the body, the dust, the hall

SenpuKit.FLAME = "rbxassetid://129918537976953"
-- Gold flames off the body (`set(rate share)`), for a lifter whether or not they own the outfit.
function SenpuKit.flames(folder: Instance, figure: Model, k: number): (number) -> ()
	local made: { ParticleEmitter } = {}
	for name, rate in pairs({ UpperTorso = 12, LowerTorso = 8, LeftUpperArm = 4, RightUpperArm = 4, LeftUpperLeg = 5, RightUpperLeg = 5 }) do
		local part = figure:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local at = Tools.spot(folder, "Flame" .. name, part.Size * 0.9)
			at.Anchored, at.Massless = false, true
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.Parent = part, at, at
			at.CFrame = part.CFrame
			local wide = math.clamp(part.Size.X, 0.7, 2.4)
			local e = Tools.emitter(at, { Texture = SenpuKit.FLAME, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
				FlipbookFramerate = NumberRange.new(1), FlipbookStartRandom = true, Color = ColorSequence.new(rgb(255, 140, 20), rgb(226, 44, 0)), LightEmission = 0.3, Brightness = 1.8, LightInfluence = 0,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * wide), NumberSequenceKeypoint.new(0.35, 1.25 * wide), NumberSequenceKeypoint.new(1, 0.15 * wide) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.5), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.6, 1.0), Speed = NumberRange.new(2 * k, 4 * k), Rotation = NumberRange.new(-8, 8), EmissionDirection = Enum.NormalId.Top,
				Shape = Enum.ParticleEmitterShape.Box, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, ZOffset = -0.5 })
			e:SetAttribute("Most", rate)
			table.insert(made, e)
		end
	end
	-- (let out by hand: a Rate draws nothing at low graphics settings, client World/GearGlow)
	local owed: { number } = table.create(#made, 0)
	local last = os.clock()
	return function(share: number)
		local now = os.clock()
		local passed = math.min(now - last, 0.1)
		last = now
		for i, e in ipairs(made) do
			owed[i] += if share > 0.02 then (e:GetAttribute("Most") :: number) * share * passed else 0
			local whole = math.floor(owed[i])
			if whole > 0 then
				owed[i] -= whole
				e:Emit(whole)
			end
		end
	end
end

-- Dust and torn wind pushed out along the floor from one point.
function SenpuKit.dust(folder: Instance, k: number): (Vector3, number) -> ()
	local at = Tools.spot(folder, "SenpuDust", V(1.6, 0.2, 1.6) * k)
	local dust = Tools.emitter(at, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(214, 206, 192), rgb(150, 140, 126)), LightInfluence = 0.7,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * k), NumberSequenceKeypoint.new(1, 3.6 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(9 * k, 17 * k), Drag = 4, SpreadAngle = Vector2.new(180, 4), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
		EmissionDirection = Enum.NormalId.Front, Acceleration = V(0, 1.2, 0) })
	return function(where: Vector3, count: number)
		at.CFrame = CFrame.new(where + UP * 0.25)
		dust:Emit(count)
	end
end

-- The hall on the lifter's own screen: `set(dim, gold)`: darker and bluer round the ball; everything in gold light.
function SenpuKit.look(): ((number, number) -> (), () -> ())
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name, tint.Enabled = "SenpuLook", false
	tint.Parent = Lighting
	local white, blue, gold = Color3.new(1, 1, 1), rgb(196, 200, 222), rgb(255, 236, 206)
	return function(dim: number, warm: number)
		tint.Enabled = dim > 0.01 or warm > 0.01
		tint.Brightness = -0.12 * dim + 0.03 * warm
		tint.Contrast, tint.Saturation = 0.18 * dim + 0.10 * warm, -0.12 * dim + 0.10 * warm
		tint.TintColor = white:Lerp(blue, dim):Lerp(gold, warm)
	end, function()
		tint:Destroy()
	end
end

-- `once(name, when, what)`: what a scene does a single time.
function SenpuKit.onces(): (string, boolean, () -> ()) -> ()
	local done: { [string]: boolean } = {}
	return function(name, when, what)
		if when and not done[name] then
			done[name] = true
			what()
		end
	end
end

-- 0..1 there and back: in from `a` to `b`, out from `c` to `d`.
function SenpuKit.during(a: number, b: number, c: number, d: number, t: number): number
	return ease(a, b, t) * (1 - ease(c, d, t))
end

return SenpuKit
