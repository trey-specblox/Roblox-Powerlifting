--!strict
--[[
	ArmReach
	Client / World

	Puts a standing or seated R15 figure's hand somewhere: on a counter, on a keyboard, up to the mouth with a mug. The
	shoulder and the elbow are turned so the PALM lands on `spot`, the elbow bends toward `elbow`, and the hand points its
	fingers and turns its palm the way asked, so a hand really lies on what it works on. Joint turns only (visual); no
	part is moved or stretched, and an arm that cannot reach stops nearly straight in that direction.
]]

local ArmReach = {}

export type Joints = { [string]: AnimationConstraint }

local function turnOf(from: Vector3, to: Vector3): CFrame
	local a, b = from.Unit, to.Unit
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end

-- The far side of a joint, its near side being at `base`, with the joint turned by `turn`.
local function past(base: CFrame, joint: AnimationConstraint, turn: CFrame): CFrame
	return base * (joint.Attachment0 :: Attachment).CFrame * turn * (joint.Attachment1 :: Attachment).CFrame:Inverse()
end

local function whole(joint: AnimationConstraint?): boolean
	return joint ~= nil and joint.Attachment0 ~= nil and joint.Attachment1 ~= nil
end

-- Where the chest is now, from the root part and the joints' turns (never a frame late).
function ArmReach.chest(root: BasePart, joints: Joints): CFrame?
	if not (whole(joints.Root) and whole(joints.Waist)) then
		return nil
	end
	return past(past(root.CFrame, joints.Root, joints.Root.Transform), joints.Waist, joints.Waist.Transform)
end

-- Where the head is now.
function ArmReach.head(root: BasePart, joints: Joints): CFrame?
	local chest = ArmReach.chest(root, joints)
	return if chest and whole(joints.Neck) then past(chest, joints.Neck, joints.Neck.Transform) else nil
end

--[[
	`side` "Right" or "Left". `spot`, `elbow` (a direction), `fingers` and `palm` (the way the palm faces) in the world.
	`share` 0..1 blends from the pose the arm already has.
]]
function ArmReach.place(root: BasePart, joints: Joints, side: string, spot: Vector3, elbow: Vector3, fingers: Vector3,
	palm: Vector3, share: number?)
	local shoulder, bend, wrist = joints[side .. "Shoulder"], joints[side .. "Elbow"], joints[side .. "Wrist"]
	local chest = ArmReach.chest(root, joints)
	if chest == nil or not (whole(shoulder) and whole(bend) and whole(wrist)) then
		return
	end
	local out = if side == "Left" then -1 else 1
	fingers = fingers.Unit
	palm = (palm - fingers * palm:Dot(fingers)).Unit
	-- (at rest a hand hangs fingers down, palm in: +X on the left hand, -X on the right)
	local x = palm * -out
	local hand = CFrame.fromMatrix(Vector3.zero, x, -fingers, x:Cross(-fingers))
	local wristAt = (wrist.Attachment1 :: Attachment).CFrame
	local goal = spot + hand:VectorToWorldSpace(wristAt.Position)

	-- the arm hanging straight, then the two turns that bring the wrist to the goal
	local joint0 = chest * (shoulder.Attachment0 :: Attachment).CFrame
	local upper0 = past(chest, shoulder, CFrame.identity)
	local s = joint0.Position
	local e0 = (upper0 * (bend.Attachment0 :: Attachment).CFrame).Position
	local w0 = (past(upper0, bend, CFrame.identity) * (wrist.Attachment0 :: Attachment).CFrame).Position
	local a, b = (e0 - s).Magnitude, (w0 - e0).Magnitude
	local way = goal - s
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.995)
	local along = way.Unit
	local pole = elbow - along * elbow:Dot(along)
	pole = if pole.Magnitude < 1e-3 then root.CFrame.LookVector * -1 else pole.Unit
	local foot = (a * a - b * b + far * far) / (2 * far)
	local bent = s + along * foot + pole * math.sqrt(math.max(a * a - foot * foot, 0))
	local first = joint0.Rotation:Inverse() * turnOf(e0 - s, bent - s) * joint0.Rotation
	local upper = past(chest, shoulder, first)
	local joint1 = upper * (bend.Attachment0 :: Attachment).CFrame
	local w1 = (past(upper, bend, CFrame.identity) * (wrist.Attachment0 :: Attachment).CFrame).Position
	local second = joint1.Rotation:Inverse() * turnOf(w1 - joint1.Position, s + along * far - joint1.Position) * joint1.Rotation
	local joint2 = past(upper, bend, second) * (wrist.Attachment0 :: Attachment).CFrame
	local third = joint2.Rotation:Inverse() * hand * wristAt.Rotation
	local u = share or 1
	if u >= 1 then
		shoulder.Transform, bend.Transform, wrist.Transform = first, second, third
	else
		shoulder.Transform = shoulder.Transform:Lerp(first, u)
		bend.Transform = bend.Transform:Lerp(second, u)
		wrist.Transform = wrist.Transform:Lerp(third, u)
	end
end

--[[
	The same for a leg: the ANKLE goes to `spot`, the knee bends toward `knee`, the toes point along `toes` with the shin side
	of the foot toward `up`. For feet up on a desk (CoachRoomMoves), swinging off a sofa.
]]
function ArmReach.leg(root: BasePart, joints: Joints, side: string, spot: Vector3, knee: Vector3, toes: Vector3, up: Vector3)
	local hip, bend, ankle = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"]
	if not (whole(joints.Root) and whole(hip) and whole(bend) and whole(ankle)) then
		return
	end
	local pelvis = past(root.CFrame, joints.Root, joints.Root.Transform)
	local joint0 = pelvis * (hip.Attachment0 :: Attachment).CFrame
	local upper0 = past(pelvis, hip, CFrame.identity)
	local s = joint0.Position
	local k0 = (upper0 * (bend.Attachment0 :: Attachment).CFrame).Position
	local a0 = (past(upper0, bend, CFrame.identity) * (ankle.Attachment0 :: Attachment).CFrame).Position
	local a, b = (k0 - s).Magnitude, (a0 - k0).Magnitude
	local way = spot - s
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.995)
	local along = way.Unit
	local pole = knee - along * knee:Dot(along)
	pole = if pole.Magnitude < 1e-3 then root.CFrame.UpVector else pole.Unit
	local foot = (a * a - b * b + far * far) / (2 * far)
	local bent = s + along * foot + pole * math.sqrt(math.max(a * a - foot * foot, 0))
	local first = joint0.Rotation:Inverse() * turnOf(k0 - s, bent - s) * joint0.Rotation
	local upper = past(pelvis, hip, first)
	local joint1 = upper * (bend.Attachment0 :: Attachment).CFrame
	local a1 = (past(upper, bend, CFrame.identity) * (ankle.Attachment0 :: Attachment).CFrame).Position
	local second = joint1.Rotation:Inverse() * turnOf(a1 - joint1.Position, s + along * far - joint1.Position) * joint1.Rotation
	local joint2 = past(upper, bend, second) * (ankle.Attachment0 :: Attachment).CFrame
	hip.Transform, bend.Transform = first, second
	ankle.Transform = joint2.Rotation:Inverse() * CFrame.lookAlong(Vector3.zero, toes, up) * (ankle.Attachment1 :: Attachment).CFrame.Rotation
end

-- How long a leg is, hip to ankle, and where its hip is now.
function ArmReach.legLength(root: BasePart, joints: Joints): number
	local hip, bend, ankle = joints.RightHip, joints.RightKnee, joints.RightAnkle
	if not (whole(hip) and whole(bend) and whole(ankle)) then
		return 0
	end
	return ((hip.Attachment1 :: Attachment).CFrame.Position - (bend.Attachment0 :: Attachment).CFrame.Position).Magnitude
		+ ((bend.Attachment1 :: Attachment).CFrame.Position - (ankle.Attachment0 :: Attachment).CFrame.Position).Magnitude
end

return ArmReach
