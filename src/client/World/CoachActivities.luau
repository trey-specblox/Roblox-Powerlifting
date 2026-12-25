--!strict
--[[
	CoachActivities
	Client / World

	What the coaches do in their upstairs rooms (user 2026-12-23: "doing something some type of animation";
	CoachRoomsConfig says who does what): teaching at the chalkboard, posing for the camera, watching the meet on the
	sofa, showing off the trophies, warm-up squats, going over the plan. Each player's screen moves them (visual only), and
	only while they are near.

	A movement is a list of poses with a time each; between two poses every joint eases from one to the next, so nothing
	jumps. A pose turns joints, in degrees, from standing with the arms down: x swings a limb forward, z out to its own
	side, y turns it round itself (a "z" or "y" is mirrored for the left side). The squats are worked out from the
	coach's own legs, with the feet kept exactly where they stand. The hands never touch anything, so the poses fit every
	coach's build. The other people in the gym (GymPeople) are moved here too, by GymPeopleMoves.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CoachRoomsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))

local GymPeopleMoves = require(script.Parent:WaitForChild("GymPeopleMoves"))

local CoachActivities = {}

local NEAR_STUDS = 110 -- farther away a coach holds still
local V = Vector3.new

type Pose = { [string]: Vector3 }
type Step = { hold: number, ease: number, pose: Pose }

-- Joint names without a side: R... and L... below are the right and the left one.
local JOINTS = { RS = "RightShoulder", RE = "RightElbow", RW = "RightWrist", LS = "LeftShoulder", LE = "LeftElbow",
	LW = "LeftWrist", Waist = "Waist", Neck = "Neck" }

local TALK_A = { RS = V(28, -18, 12), RE = V(78, 0, 0), LS = V(6, 0, 6), LE = V(12, 0, 0), Neck = V(0, 14, 0), Waist = V(0, 4, 0) }
local TALK_B = { RS = V(40, 6, 24), RE = V(52, 0, 0), LS = V(6, 0, 6), LE = V(12, 0, 0), Neck = V(-3, -16, 0), Waist = V(0, -5, 0) }
-- Both arms up in a double biceps: the upper arms level, the forearms up and a little in.
local BICEPS = { RS = V(0, -90, 92), RE = V(118, 0, 0), LS = V(0, -90, 92), LE = V(118, 0, 0), Neck = V(4, 0, 0), Waist = V(3, 0, 0) }
local SIDE_LOOK = table.clone(BICEPS)
SIDE_LOOK.Neck = V(2, 28, 0)
-- The clipboard held up in the left hand, its face to him.
local READING = { LS = V(16, 0, 8), LE = V(62, 80, 0), RS = V(4, 0, 6), RE = V(16, 0, 0), Neck = V(-18, 16, 0) }

local MOVES: { [string]: { Step } } = {
	-- Beside the chalkboard (on his left): explains, then points his open hand at it, and looks back at the class.
	Teach = {
		{ hold = 1.2, ease = 0.8, pose = TALK_A }, { hold = 0.8, ease = 0.6, pose = TALK_B },
		{ hold = 1.0, ease = 0.6, pose = TALK_A },
		{ hold = 2.4, ease = 0.9, pose = { RS = V(20, 0, 78), RE = V(22, 0, 0), LS = V(6, 0, 6), LE = V(12, 0, 0),
			Neck = V(0, -42, 0), Waist = V(0, -14, 0) } },
		{ hold = 1.2, ease = 0.8, pose = TALK_B },
	},
	-- In front of the press wall: a double biceps held for the camera, a look to the side, then he shakes it out.
	Film = {
		{ hold = 1.6, ease = 0.7, pose = {} }, { hold = 2.2, ease = 0.9, pose = BICEPS }, { hold = 1.8, ease = 0.7, pose = SIDE_LOOK },
		{ hold = 0.5, ease = 0.7, pose = { RS = V(-8, 0, 14), LS = V(-8, 0, 14), RE = V(14, 0, 0), LE = V(14, 0, 0), Neck = V(-6, 0, 0) } },
		{ hold = 0.4, ease = 0.4, pose = { RS = V(14, 0, 10), LS = V(14, 0, 10), RE = V(20, 0, 0), LE = V(20, 0, 0) } },
	},
	-- On the sofa, hands on the thighs: watches the TV, a look round, a nod at a good lift.
	Relax = {
		{ hold = 3.0, ease = 1.0, pose = { Neck = V(4, 0, 0) } }, { hold = 0.2, ease = 0.35, pose = { Neck = V(-10, 0, 0) } },
		{ hold = 0.2, ease = 0.35, pose = { Neck = V(6, 0, 0) } }, { hold = 0.2, ease = 0.35, pose = { Neck = V(-9, 0, 0) } },
		{ hold = 2.6, ease = 0.8, pose = { Neck = V(3, 0, 0) } }, { hold = 1.6, ease = 1.0, pose = { Neck = V(0, 34, 0) } },
		{ hold = 2.0, ease = 1.1, pose = { Neck = V(2, -12, 0) } },
	},
	-- Among the trophies: shows the cases on one side, then the podium on the other.
	Admire = {
		{ hold = 1.4, ease = 0.9, pose = { Neck = V(4, 0, 0) } },
		{ hold = 2.2, ease = 1.0, pose = { LS = V(24, 0, 66), LE = V(26, 0, 0), Neck = V(4, 40, 0), Waist = V(0, 12, 0) } },
		{ hold = 1.0, ease = 0.9, pose = TALK_A },
		{ hold = 2.2, ease = 1.0, pose = { RS = V(24, 0, 66), RE = V(26, 0, 0), Neck = V(4, -40, 0), Waist = V(0, -12, 0) } },
		{ hold = 1.0, ease = 0.9, pose = TALK_B },
	},
	-- At his desk: reads his clipboard, looks up at the board, reads on.
	Plan = {
		{ hold = 3.6, ease = 1.0, pose = READING },
		{ hold = 1.8, ease = 0.9, pose = { LS = V(18, 0, 6), LE = V(48, 70, 0), RS = V(4, 0, 6), RE = V(12, 0, 0), Neck = V(4, -36, 0), Waist = V(0, -8, 0) } },
		{ hold = 2.6, ease = 0.9, pose = READING }, { hold = 1.6, ease = 0.9, pose = { Neck = V(2, 18, 0), LS = V(8, 0, 6), LE = V(20, 0, 0) } },
	},
}

-- Warm-up squats: this many, each this long, then a breather with the arms swinging.
local SQUATS, SQUAT_SECONDS, REST_SECONDS = 5, 2.8, 7
local THIGH, SHIN, LEAN = math.rad(92), math.rad(28), math.rad(34)

type Figure = { model: Model, root: BasePart, activity: string, joints: { [string]: AnimationConstraint }, start: number,
	feet: Vector3?, work: Vector3? }
local figures: { [Model]: Figure } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function turn(degrees: Vector3, left: boolean): CFrame
	local side = if left then -1 else 1
	return CFrame.fromOrientation(0, 0, math.rad(degrees.Z) * side) * CFrame.Angles(math.rad(degrees.X), 0, 0)
		* CFrame.Angles(0, math.rad(degrees.Y) * side, 0)
end

local function setPose(figure: Figure, from: Pose, to: Pose, share: number, breath: number)
	for short, name in pairs(JOINTS) do
		local joint = figure.joints[name]
		if joint then
			local left = string.sub(short, 1, 1) == "L"
			local a, b = turn(from[short] or Vector3.zero, left), turn(to[short] or Vector3.zero, left)
			local now = a:Lerp(b, share)
			if short == "Waist" then
				now *= CFrame.Angles(math.rad(0.9 * breath), 0, 0)
			elseif short == "RS" or short == "LS" then
				now *= CFrame.Angles(math.rad(1.2 * breath), 0, 0)
			end
			joint.Transform = now
		end
	end
end

local function play(figure: Figure, steps: { Step }, t: number)
	local total = 0
	for _, step in ipairs(steps) do
		total += step.ease + step.hold
	end
	local at = t % total
	local before = steps[#steps].pose
	for _, step in ipairs(steps) do
		if at < step.ease + step.hold then
			setPose(figure, before, step.pose, smooth(at / step.ease), math.sin(t * 1.7))
			return
		end
		at -= step.ease + step.hold
		before = step.pose
	end
end

-- Where the ankles are, seen from the root part, with the joints as they are now.
local function feetOf(figure: Figure): Vector3?
	local function along(from: CFrame, name: string): CFrame?
		local joint = figure.joints[name]
		local a, b = joint and joint.Attachment0, joint and joint.Attachment1
		return if a and b then from * a.CFrame * joint.Transform * b.CFrame:Inverse() else nil
	end
	local sum = Vector3.zero
	for _, side in ipairs({ "Right", "Left" }) do
		local at: CFrame? = along(CFrame.new(), "Root")
		for _, name in ipairs({ "Hip", "Knee", "Ankle" }) do
			at = at and along(at, side .. name)
		end
		if at == nil then
			return nil
		end
		sum += (at :: CFrame).Position / 2
	end
	return sum
end

-- The squats: `depth` 0 standing, 1 at the bottom. The feet stay flat and where they are; the hips follow from the legs.
local function squat(figure: Figure, depth: number, breath: number, swing: number)
	local j = figure.joints
	local thigh, shin, lean = THIGH * depth, SHIN * depth, LEAN * depth
	if j.Root == nil then
		return
	end
	j.Root.Transform = CFrame.new()
	for _, side in ipairs({ "Right", "Left" }) do
		for _, name in ipairs({ "Hip", "Knee", "Ankle" }) do
			if j[side .. name] then
				j[side .. name].Transform = CFrame.new()
			end
		end
	end
	local planted = figure.feet or feetOf(figure)
	figure.feet = planted
	j.Root.Transform = CFrame.Angles(-lean, 0, 0)
	for _, side in ipairs({ "Right", "Left" }) do
		if j[side .. "Hip"] and j[side .. "Knee"] and j[side .. "Ankle"] then
			j[side .. "Hip"].Transform = CFrame.Angles(thigh + lean, 0, 0)
			j[side .. "Knee"].Transform = CFrame.Angles(-(thigh + shin), 0, 0)
			j[side .. "Ankle"].Transform = CFrame.Angles(shin, 0, 0)
		end
	end
	local feet = feetOf(figure)
	if planted and feet then
		j.Root.Transform = CFrame.new(planted - feet) * j.Root.Transform
	end
	-- Arms straight ahead at the bottom, swinging loosely between the sets; the eyes stay ahead.
	local arms = math.deg(lean) + 84 * depth
	local pose = { RS = V(arms + swing, 0, 5), LS = V(arms - swing, 0, 5), RE = V(8, 0, 0), LE = V(8, 0, 0),
		Neck = V(math.deg(lean) * 0.8, 0, 0) }
	setPose(figure, pose, pose, 1, breath * (1 - depth))
end

local function step(figure: Figure, now: number)
	local t = now - figure.start
	if figure.activity == "Squats" then
		local at = t % (SQUATS * SQUAT_SECONDS + REST_SECONDS)
		local depth, swing = 0, 0
		if at < SQUATS * SQUAT_SECONDS then
			local part = at % SQUAT_SECONDS / SQUAT_SECONDS
			-- down in half, a moment at the bottom, up quicker, a breath at the top
			depth = if part < 0.42 then smooth(part / 0.42) elseif part < 0.5 then 1 else 1 - smooth((part - 0.5) / 0.32)
		else
			local rest = at - SQUATS * SQUAT_SECONDS
			swing = 16 * math.sin(rest * 3) * smooth(rest / 1.2) * smooth((REST_SECONDS - rest) / 1.2)
		end
		squat(figure, depth, math.sin(t * 2.4), swing)
	elseif MOVES[figure.activity] then
		play(figure, MOVES[figure.activity], t)
	elseif GymPeopleMoves.Moves[figure.activity] then
		GymPeopleMoves.Moves[figure.activity](figure, t, function(pose)
			setPose(figure, pose, pose, 1, math.sin(t * 1.7))
		end)
	end
end

local function add(model: Instance)
	-- (only the coaches in the world: the dialogue's portrait is a copy of one, tags and all)
	if not model:IsA("Model") or figures[model] or not model:IsDescendantOf(Workspace) then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 20)
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local joints: { [string]: AnimationConstraint } = {}
	local function note(d: Instance)
		if d:IsA("AnimationConstraint") then
			joints[d.Name] = d
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		note(d)
	end
	model.DescendantAdded:Connect(note) -- (its parts can stream in late)
	-- (each starts somewhere else in his routine, so two of them never move alike)
	figures[model] = { model = model, root = root, activity = tostring(model:GetAttribute(CoachRoomsConfig.ActivityAttribute)),
		joints = joints, start = os.clock() - math.random() * 8,
		work = model:GetAttribute(CoachRoomsConfig.WorkAttribute) :: Vector3? }
end

local CLOSE_STUDS, HALF_RATE_STUDS = 22, 70
local frame = 0
function CoachActivities.start()
	for _, model in ipairs(CollectionService:GetTagged(CoachRoomsConfig.ActivityTag)) do
		task.spawn(add, model)
	end
	CollectionService:GetInstanceAddedSignal(CoachRoomsConfig.ActivityTag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(CoachRoomsConfig.ActivityTag):Connect(function(model)
		figures[model :: Model] = nil
	end)
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local eye, now = camera.CFrame.Position, os.clock()
		frame += 1
		for _, figure in pairs(figures) do
			-- (their routine runs on the clock, so one that is behind the camera can rest and is right again when seen; from
			--  far off every second frame is enough)
			local away = (figure.root.Position - eye).Magnitude
			if away < NEAR_STUDS and (away < CLOSE_STUDS or (select(2, camera:WorldToViewportPoint(figure.root.Position)) and (away < HALF_RATE_STUDS or frame % 2 == 0))) then
				step(figure, now)
			end
		end
	end)
end

return CoachActivities
