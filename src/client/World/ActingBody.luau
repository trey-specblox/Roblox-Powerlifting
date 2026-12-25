--!strict
--[[
	ActingBody
	Client / World

	POSES A REAL CHARACTER FRAME BY FRAME, whatever its size (the set moves: client Meet/ActedMoves). A fixed animation is
	made for one body; here the feet are put on spots on the floor and the hands on the things they hold, and the joints
	are worked out from there, so an oar is in the hand on a 59 kg and on a 120 kg lifter alike (ArmReach for the arms).
	Joint turns only: no part is moved out of its joint, stretched or reshaped.

	Every frame, after the character's own animations (RunService.PreSimulation):
		body:begin()  ...hips, spine, foot, hand, hold...  body:finish(share)
	`share` blends from what its own animations show (0) to the pose given (1). Looks only, on this screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HandShapeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HandShapeConfig"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))

local ActingBody = {}
ActingBody.__index = ActingBody

local rad = math.rad
local SIDES = { "Left", "Right" }

export type Body = typeof(setmetatable({} :: {
	model: Model,
	root: BasePart,
	joints: ArmReach.Joints,
	was: { [AnimationConstraint]: CFrame },
	sole: number, -- the soles under the root part, standing
	hip: number, -- the hip joints over the soles
	hipOut: number, -- a hip joint out from the middle
	ankle: number, -- an ankle over its sole
	shoulder: number, -- the shoulder joints over the soles
	shoulderOut: number,
	tall: number, -- 1 on a 93 kg lifter
	fingers: { [string]: { way: Vector3, elbow: Vector3, thumb: number, frame: number, at: number } }, -- how each hand last lay on what it holds
	frame: number, -- how many times it has been posed
	holes: { [string]: Vector3 }, -- where a held bar runs through the closed hand, from the hand part's middle
}, ActingBody))

local function past(base: CFrame, joint: AnimationConstraint, turn: CFrame): CFrame
	return base * (joint.Attachment0 :: Attachment).CFrame * turn * (joint.Attachment1 :: Attachment).CFrame:Inverse()
end

local function turnOf(from: Vector3, to: Vector3): CFrame
	local a, b = from.Unit, to.Unit
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end

function ActingBody.new(model: Model): Body?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local joints: ArmReach.Joints = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			joints[d.Name] = d
		end
	end
	for _, name in ipairs({ "Root", "Waist", "Neck", "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle",
		"LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist" }) do
		if joints[name] == nil then
			return nil
		end
	end
	local rest = CFrame.identity
	local lower = past(rest, joints.Root, rest)
	local hip = (lower * (joints.LeftHip.Attachment0 :: Attachment).CFrame).Position
	local shin = past(past(lower, joints.LeftHip, rest), joints.LeftKnee, rest)
	local ankle = (shin * (joints.LeftAnkle.Attachment0 :: Attachment).CFrame).Position
	local foot = past(shin, joints.LeftAnkle, rest)
	local footPart = model:FindFirstChild("LeftFoot")
	local sole = foot.Position.Y - (if footPart and footPart:IsA("BasePart") then footPart.Size.Y / 2 else 0.15)
	local shoulder = (past(lower, joints.Waist, rest) * (joints.LeftShoulder.Attachment0 :: Attachment).CFrame).Position
	local holes: { [string]: Vector3 } = {}
	local shapes = model:FindFirstChild(HandShapeConfig.FolderName)
	for _, side in ipairs(SIDES) do
		local out = if side == "Left" then 1 else -1
		holes[side] = Vector3.new(0.17 * out, -0.09, 0.08)
		local shape = shapes and shapes:FindFirstChild("Grip_" .. side)
		local hand = model:FindFirstChild(side .. "Hand")
		if shape and shape:IsA("BasePart") and hand and hand:IsA("BasePart") then
			local by = shape.Size.X / HandShapeConfig.Meshes["Grip_" .. side].size.X
			local hole = HandShapeConfig.Holes.Grip
			local at = hand.CFrame:ToObjectSpace(shape.CFrame) * (Vector3.new(hole.X * out, hole.Y, hole.Z) * by)
			if at.Magnitude < 0.8 then
				holes[side] = at
			end
		end
	end
	return setmetatable({
		model = model, root = root, joints = joints, was = {},
		sole = -sole, hip = hip.Y - sole, hipOut = math.abs(hip.X), ankle = ankle.Y - sole,
		shoulder = shoulder.Y - sole, shoulderOut = math.abs(shoulder.X), tall = (shoulder.Y - sole) / 4.75, holes = holes, fingers = {}, frame = 0,
	}, ActingBody) :: any
end

-- The floor under it, facing the way it faces.
function ActingBody.floor(self: Body): CFrame
	local at = self.root.Position - Vector3.new(0, self.sole, 0)
	local look = self.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	return CFrame.lookAlong(at, if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis)
end

-- `over`: the character's own animation goes on underneath (a walk), and only what is posed here changes.
function ActingBody.begin(self: Body, over: boolean?)
	self.frame += 1
	for _, joint in pairs(self.joints) do
		self.was[joint] = joint.Transform
		if over then
			continue
		end
		joint.Transform = CFrame.identity
	end
end

-- The hips: moved (studs, the root's own right / up / back) and turned (degrees: `lean` forward, `twist` to its left, `roll`).
function ActingBody.hips(self: Body, move: Vector3, lean: number, twist: number?, roll: number?)
	self.joints.Root.Transform = CFrame.new(move) * CFrame.Angles(rad(-lean), rad(twist or 0), rad(roll or 0))
end

-- A joint ("Waist", "Neck") turned a little more than its own animation has it: up, to its left, sideways (degrees).
function ActingBody.turn(self: Body, joint: string, up: number, left: number, sideways: number)
	local j = self.joints[joint]
	j.Transform *= CFrame.Angles(rad(up), rad(left), rad(sideways))
end

-- Takes `share` of what its own animation does with a joint away (someone standing idle looks about just as they please).
function ActingBody.still(self: Body, joint: string, share: number)
	local j = self.joints[joint]
	j.Transform = j.Transform:Lerp(CFrame.identity, share)
end

-- The chest on the hips and the head on the chest: x up (minus = bent forward, looking down), y to its left, z sideways.
function ActingBody.spine(self: Body, waist: Vector3, neck: Vector3)
	self.joints.Waist.Transform = CFrame.Angles(rad(waist.X), rad(waist.Y), rad(waist.Z))
	self.joints.Neck.Transform = CFrame.Angles(rad(neck.X), rad(neck.Y), rad(neck.Z))
end

--[[
	A foot: its ankle over `spot` (on the floor, in the world), `lift` studs off it, its toes `yaw` degrees out and its heel
	`tip` degrees up. The knee bends over the toes.
]]
function ActingBody.foot(self: Body, side: string, spot: Vector3, lift: number?, yaw: number?, tip: number?)
	local j = self.joints
	local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
	local out = if side == "Left" then 1 else -1
	local lower = past(self.root.CFrame, j.Root, j.Root.Transform)
	local floor = self:floor()
	local flat = floor.Rotation * CFrame.Angles(0, rad((yaw or 8) * out), 0)
	local heel = rad(tip or 0)
	-- (on its toes the ankle goes up and forward, the toe edge stays where it is)
	local toe = 0.52 * self.tall
	local goal = spot + Vector3.new(0, self.ankle + (lift or 0) + toe * math.sin(heel), 0) + flat.LookVector * toe * (1 - math.cos(heel))
	local foot = flat * CFrame.Angles(-heel, 0, 0)

	local joint0 = lower * (hip.Attachment0 :: Attachment).CFrame
	local upper0 = past(lower, hip, CFrame.identity)
	local s = joint0.Position
	local k0 = (upper0 * (knee.Attachment0 :: Attachment).CFrame).Position
	local a0 = (past(upper0, knee, CFrame.identity) * (ankle.Attachment0 :: Attachment).CFrame).Position
	local a, b = (k0 - s).Magnitude, (a0 - k0).Magnitude
	local way = goal - s
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.998)
	local along = way.Unit
	local pole = flat.LookVector - along * flat.LookVector:Dot(along)
	pole = if pole.Magnitude < 1e-3 then lower.LookVector else pole.Unit
	local at = (a * a - b * b + far * far) / (2 * far)
	local bent = s + along * at + pole * math.sqrt(math.max(a * a - at * at, 0))
	local first = joint0.Rotation:Inverse() * turnOf(k0 - s, bent - s) * joint0.Rotation
	-- (the thigh turned about itself, so the kneecap looks where the knee bends)
	local upper = past(lower, hip, first)
	local joint1 = upper * (knee.Attachment0 :: Attachment).CFrame
	local shin0 = (past(upper, knee, CFrame.identity) * (ankle.Attachment0 :: Attachment).CFrame).Position
	local second = joint1.Rotation:Inverse() * turnOf(shin0 - joint1.Position, s + along * far - joint1.Position) * joint1.Rotation
	local joint2 = past(upper, knee, second) * (ankle.Attachment0 :: Attachment).CFrame
	hip.Transform, knee.Transform = first, second
	ankle.Transform = joint2.Rotation:Inverse() * foot.Rotation * (ankle.Attachment1 :: Attachment).CFrame.Rotation
end

-- Both feet flat, `wide` studs apart from the middle each, the right one `ahead` of the left.
function ActingBody.stand(self: Body, wide: number, ahead: number?, yaw: number?)
	local floor = self:floor()
	local z = (ahead or 0) / 2
	self:foot("Left", floor * Vector3.new(-wide, 0, z), 0, yaw)
	self:foot("Right", floor * Vector3.new(wide, 0, -z), 0, yaw)
end

function ActingBody.chest(self: Body): CFrame
	return ArmReach.chest(self.root, self.joints) :: CFrame
end

function ActingBody.head(self: Body): CFrame
	return ArmReach.head(self.root, self.joints) :: CFrame
end

-- An open hand with its middle at `spot` (ArmReach.place).
function ActingBody.hand(self: Body, side: string, spot: Vector3, elbow: Vector3, fingers: Vector3, palm: Vector3, share: number?)
	ArmReach.place(self.root, self.joints, side, spot, elbow, fingers, palm, share)
end

-- `from` turned about `axis` toward `to`, by `most` radians at the most (both laid square to the axis first).
local function turnTo(from: Vector3, to: Vector3, axis: Vector3, most: number): Vector3
	from -= axis * from:Dot(axis)
	to -= axis * to:Dot(axis)
	if from.Magnitude < 0.02 or to.Magnitude < 0.02 then
		return if from.Magnitude < 0.02 then to else from
	end
	from, to = from.Unit, to.Unit
	local angle = math.atan2(from:Cross(to):Dot(axis), from:Dot(to))
	return CFrame.fromAxisAngle(axis, math.clamp(angle, -most, most)):VectorToWorldSpace(from)
end
local WRIST_SPEED = math.rad(700)
local ELBOW_SPEED = math.rad(420)

--[[
	A hand closed round something straight: `point` on it, `along` the way it runs, `palm` about the way the palm faces.
	The fingers point on from the shoulder, across it. The middle of what is held lies in the closed hand's own hole.
]]
function ActingBody.hold(self: Body, side: string, point: Vector3, along: Vector3, palm: Vector3, elbow: Vector3, share: number?, thing: string?)
	local axis = along.Unit
	palm = (palm - axis * palm:Dot(axis)).Unit
	local shoulder = self:chest() * (self.joints[side .. "Shoulder"].Attachment0 :: Attachment).CFrame.Position
	-- (a fist round a shaft lies in line with its arm, and its thumb keeps pointing at the same end of the shaft for as long
	-- as it holds: chosen from `palm` once, or a wrist would flip over as the thing swings past the shoulder)
	-- (`thing` names what is held, where a hand passes from one thing to the next: each has its own)
	local held = side .. (thing or "")
	local before = self.fingers[held]
	if before and self.frame - before.frame > 1 then
		before = nil
	end
	local reach = (point - shoulder).Unit
	local fingers = reach - axis * reach:Dot(axis)
	if fingers.Magnitude < 0.05 then
		fingers = axis:Cross(palm)
	end
	fingers = fingers.Unit
	elbow = elbow - reach * reach:Dot(elbow)
	if before then
		-- (and neither the wrist nor the elbow ever swings round faster than a body can)
		local dt = math.clamp(os.clock() - before.at, 1 / 240, 1 / 20)
		fingers = turnTo(before.way, fingers, axis, WRIST_SPEED * dt)
		elbow = turnTo(before.elbow, elbow, reach, ELBOW_SPEED * dt)
	end
	local turned = axis:Cross(fingers)
	local thumb = if before then before.thumb elseif turned:Dot(palm) < 0 then -1 else 1
	palm = turned * thumb
	self.fingers[held] = { way = fingers, elbow = elbow, thumb = thumb, frame = self.frame, at = os.clock() }
	local out = if side == "Left" then -1 else 1
	local x = palm * -out
	local hand = CFrame.fromMatrix(Vector3.zero, x, -fingers, x:Cross(-fingers))
	ArmReach.place(self.root, self.joints, side, point - hand:VectorToWorldSpace(self.holes[side]), elbow, fingers, palm, share)
end

-- Which hand shape a hand shows while it holds something ("Grip", "Fist", "Point"...), or nil for the open hand.
function ActingBody.shape(self: Body, side: string, name: string?)
	local key = HandShapeConfig.HeldAttributes[side]
	if self.model:GetAttribute(key) ~= name then
		self.model:SetAttribute(key, name)
	end
end

function ActingBody.finish(self: Body, share: number)
	if share >= 1 then
		return
	end
	for _, joint in pairs(self.joints) do
		local was = self.was[joint]
		if was then
			joint.Transform = was:Lerp(joint.Transform, share)
		end
	end
end

return ActingBody
