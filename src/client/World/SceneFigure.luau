--!strict
--[[
	SceneFigure
	Client / World

	A copy of a lifter for a cutscene, on this player's screen only, and how it is posed: whole, dressed, still, moved by
	its joints. Used by the Lava set's scene (LavaForge) and by a Legendary crate (UI/CrateBurst).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))

local SceneFigure = {}

local rad = math.rad

export type Figure = { model: Model, root: BasePart, joints: ArmReach.Joints, size: number, ankle: Vector3?, face: FaceControls? }

-- `size` times as big as `source`; `headSize` makes only its head bigger or smaller.
function SceneFigure.copy(source: Model, size: number, parent: Instance, headSize: number?): Figure
	local was = source.Archivable
	source.Archivable = true
	local copy = source:Clone()
	-- (the light body for far away, World/FarBodies, is only for the people of the world)
	local light = copy:FindFirstChild(ClothesConfig.FarBodyName)
	if light then
		light:Destroy()
	end
	source.Archivable = was
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("Animator")
			or d:IsA("ForceField") or d:IsA("Tool") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			-- (ITS HUMANOID MAKES THE TORSO SOLID AGAIN. The copy that stands in while a body grows stands right inside the lifter, and
			--  threw them 13 studs up in the air each time, measured 2027-01-01: the ghosts' group touches nothing)
			d.CollisionGroup = ClothesConfig.GhostGroup
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.EvaluateStateMachine = false
	end
	-- (the humanoid's own value: it sizes the head and moves the beard with it)
	local headScale = humanoid and humanoid:FindFirstChild("HeadScale")
	if headSize and headScale and headScale:IsA("NumberValue") then
		headScale.Value *= headSize
	end
	-- (its clothes' bones, where they belong at this size: its humanoid scales them a second time as it enters the world,
	--  and the giant's singlet legs stretched out of his hips, Studio 2026-12-24)
	local bones: { [Bone]: CFrame } = {}
	if size ~= 1 then
		for _, d in ipairs(copy:GetDescendants()) do
			if d:IsA("Bone") then
				bones[d] = d.CFrame.Rotation + d.CFrame.Position * size
			end
		end
		copy:ScaleTo(copy:GetScale() * size)
	end
	-- (the head you see is a shape over the real one; the humanoid scales it a second time: held to the real one's size)
	local head, shape = copy:FindFirstChild("Head"), copy:FindFirstChild("HeadShape")
	if head and head:IsA("BasePart") and shape and shape:IsA("BasePart") then
		local function fit()
			if (shape.Size - head.Size).Magnitude > 0.01 then
				shape.Size = head.Size
			end
		end
		shape:GetPropertyChangedSignal("Size"):Connect(fit)
		head:GetPropertyChangedSignal("Size"):Connect(fit)
		task.defer(fit)
	end
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	local joints: ArmReach.Joints = {}
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("AnimationConstraint") then
			joints[d.Name] = d
			d.Transform = CFrame.new()
		end
	end
	copy.Parent = parent
	local function settle()
		for bone, at in pairs(bones) do
			bone.CFrame = at
		end
	end
	settle()
	task.defer(settle)
	return { model = copy, root = root, joints = joints, size = size, face = copy:FindFirstChildWhichIsA("FaceControls", true) }
end

-- Where a figure's ankle is, seen from its root, with the joints as they are now.
local function ankleOf(figure: Figure, side: string): Vector3?
	local at = CFrame.new()
	for _, name in ipairs({ "Root", side .. "Hip", side .. "Knee", side .. "Ankle" }) do
		local joint = figure.joints[name]
		if joint == nil or joint.Attachment0 == nil or joint.Attachment1 == nil then
			return nil
		end
		at = at * joint.Attachment0.CFrame * joint.Transform * joint.Attachment1.CFrame:Inverse()
	end
	return at.Position
end

function SceneFigure.set(figure: Figure, name: string, x: number, y: number?, z: number?)
	local joint = figure.joints[name]
	if joint then
		joint.Transform = CFrame.Angles(rad(x), rad(y or 0), rad(z or 0))
	end
end

-- The legs: `crouch` both bent, `kneel` down on the right knee (0..1 each), `lean` forward in degrees. The left foot stays
-- where it stands.
function SceneFigure.legs(figure: Figure, crouch: number, kneel: number, lean: number)
	local j = figure.joints
	if j.Root == nil then
		return
	end
	-- (kept at size 1: a figure may be shrunk while it moves)
	local scale = figure.model:GetScale()
	if figure.ankle == nil then
		local at = ankleOf(figure, "Left")
		figure.ankle = at and at / scale
	end
	SceneFigure.set(figure, "Root", -lean)
	SceneFigure.set(figure, "LeftHip", crouch * 70 + kneel * 88 + lean)
	SceneFigure.set(figure, "LeftKnee", -(crouch * 100 + kneel * 90))
	SceneFigure.set(figure, "LeftAnkle", crouch * 30 + kneel * 2)
	SceneFigure.set(figure, "RightHip", crouch * 70 - kneel * 6 + lean)
	SceneFigure.set(figure, "RightKnee", -(crouch * 100 + kneel * 84))
	SceneFigure.set(figure, "RightAnkle", crouch * 30 - kneel * 5)
	local now = ankleOf(figure, "Left")
	if now and figure.ankle then
		j.Root.Transform = CFrame.new(figure.ankle * scale - now) * j.Root.Transform
	end
end

-- A pose: how each joint is turned (x, y, z in degrees). "*Shoulder" is both shoulders, the right one's y and z mirrored
-- from the left's, + = outward.
export type Pose = { [string]: { number } }
function SceneFigure.pose(joints: Pose): Pose
	local made: Pose = {}
	for name, turn in pairs(joints) do
		if string.sub(name, 1, 1) == "*" then
			made["Right" .. string.sub(name, 2)] = { turn[1], turn[2] or 0, turn[3] or 0 }
			made["Left" .. string.sub(name, 2)] = { turn[1], -(turn[2] or 0), -(turn[3] or 0) }
		else
			made[name] = turn
		end
	end
	return made
end

-- Moves the figure `amount` (0..1) of the way from the pose it is in now to this one.
function SceneFigure.blend(figure: Figure, pose: Pose, amount: number)
	if amount <= 0 then
		return
	end
	for name, turn in pairs(pose) do
		local joint = figure.joints[name]
		if joint then
			joint.Transform = joint.Transform:Lerp(CFrame.Angles(rad(turn[1]), rad(turn[2] or 0), rad(turn[3] or 0)), amount)
		end
	end
end

-- How high a figure's hips are over its soles, standing.
function SceneFigure.hipHeight(figure: Figure): number
	local root, hip = figure.joints.Root, figure.joints.LeftHip
	if root == nil or hip == nil or root.Attachment0 == nil or root.Attachment1 == nil or hip.Attachment0 == nil then
		return 2 * figure.size
	end
	return SceneFigure.rootHeight(figure) + (root.Attachment0.CFrame * root.Attachment1.CFrame:Inverse() * hip.Attachment0.CFrame).Position.Y
end

-- The faces a lifter can make, for heads that can move theirs (an old flat face stays as it is). Looked at on the classic
-- head in Studio, 2026-12-23: its own face is a smile, so fear needs the corners of the mouth pulled right down.
local MOODS = {
	calm = {},
	worried = { ["*LipCornerDown"] = 1, ["*EyeUpperLidRaiser"] = 1, ["*InnerBrowRaiser"] = 1 },
	gasp = { ["*LipCornerDown"] = 1, JawDrop = 1, Funneler = 1, ["*EyeUpperLidRaiser"] = 1, ["*InnerBrowRaiser"] = 1 },
	scream = { ["*LipCornerDown"] = 1, JawDrop = 0.7, ["*LipStretcher"] = 1, ["*LowerLipDepressor"] = 1, ["*EyeUpperLidRaiser"] = 1, Corrugator = 1 },
	wince = { ["*EyeClosed"] = 1, ["*LipCornerDown"] = 1, ["*LipStretcher"] = 1, ["*BrowLowerer"] = 1, ["*UpperLipRaiser"] = 1, ["*LowerLipDepressor"] = 1, JawDrop = 0.3 },
	settled = { ["*EyeClosed"] = 1, ["*LipCornerPuller"] = 0.2 },
	asleep = { ["*EyeClosed"] = 1, ["*BrowLowerer"] = 1, ["*LipCornerDown"] = 0.7 }, -- (and still frowning)
	yawn = { ["*EyeClosed"] = 0.85, JawDrop = 1, ["*InnerBrowRaiser"] = 0.8 },
	grit = { ["*LipStretcher"] = 0.8, ["*LowerLipDepressor"] = 0.9, ["*UpperLipRaiser"] = 0.7, ["*LipCornerDown"] = 0.5, ["*BrowLowerer"] = 1, ["*CheekRaiser"] = 0.6 },
	inhale = { JawDrop = 0.55, Funneler = 0.6, ["*InnerBrowRaiser"] = 0.4 },
	blow = { Pucker = 1, Funneler = 0.9, ["*CheekPuff"] = 1, JawDrop = 0.15, ["*BrowLowerer"] = 0.4 },
	proud = { ["*LipCornerPuller"] = 0.7, ["*OuterBrowRaiser"] = 0.5, ["*CheekRaiser"] = 0.4 },
	awe = { JawDrop = 0.75, ["*LipCornerPuller"] = 0.35, ["*EyeUpperLidRaiser"] = 1, ["*InnerBrowRaiser"] = 0.8, ["*OuterBrowRaiser"] = 0.8 },
	joy = { ["*LipCornerPuller"] = 1, JawDrop = 0.6, ["*OuterBrowRaiser"] = 0.8 },
} :: { [string]: { [string]: number } }
local MOVES: { string } = {}
for mood, moves in pairs(MOODS) do
	local both = {}
	for name, amount in pairs(moves) do
		if string.sub(name, 1, 1) == "*" then
			both["Left" .. string.sub(name, 2)], both["Right" .. string.sub(name, 2)] = amount, amount
		else
			both[name] = amount
		end
	end
	MOODS[mood] = both
	for name in pairs(both) do
		if not table.find(MOVES, name) then
			table.insert(MOVES, name)
		end
	end
end

-- The face `amount` of the way from one mood to another.
function SceneFigure.face(figure: Figure, from: string, to: string, amount: number)
	local face = figure.face :: any
	if face == nil then
		return
	end
	local a, b = MOODS[from], MOODS[to]
	for _, name in ipairs(MOVES) do
		local start = a[name] or 0
		face[name] = start + ((b[name] or 0) - start) * amount
	end
end

function SceneFigure.openHands(figure: Figure, open: boolean)
	local shapes = figure.model:FindFirstChild("HandShapes")
	for _, side in ipairs({ "Left", "Right" }) do
		local shape = shapes and shapes:FindFirstChild("Open_" .. side)
		local hand = figure.model:FindFirstChild(side .. "Hand")
		if shape and shape:IsA("BasePart") and hand and hand:IsA("BasePart") then
			hand.Transparency, shape.Transparency = if open then 1 else 0, if open then 0 else 1
		end
	end
end

-- A figure's sole height under its root, so it stands on the ground.
function SceneFigure.rootHeight(figure: Figure): number
	local low = math.huge
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = figure.model:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			low = math.min(low, foot.Position.Y - foot.Size.Y / 2)
		end
	end
	return if low == math.huge then 3 * figure.size else figure.root.Position.Y - low
end

-- Whether a figure is dressed and shown: nothing of it still held out of sight while its clothes are made.
function SceneFigure.isDressed(figure: Model): boolean
	if figure:GetAttribute(ClothesConfig.BareAttribute) == true then
		return false
	end
	if figure:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true and figure:FindFirstChild(ClothesConfig.FolderName) == nil then
		return false -- (nothing on at all)
	end
	local old = figure:FindFirstChild(ClothesConfig.OldFolderName)
	for _, piece in ipairs(figure:GetDescendants()) do
		if piece:GetAttribute(ClothesConfig.HiddenWasAttribute) ~= nil and not (old and piece:IsDescendantOf(old)) then
			return false
		end
	end
	return true
end

-- Waits until all of `figures` are dressed, `seconds` at most: a scene never copies somebody who is between two outfits. Yields.
function SceneFigure.waitDressed(figures: { Model }, seconds: number)
	local stopAt = os.clock() + seconds
	for _, figure in ipairs(figures) do
		while not SceneFigure.isDressed(figure) and os.clock() < stopAt do
			task.wait(0.1)
		end
	end
end

-- Hides a real character on this screen (its copy is playing); call it every frame while it is hidden.
function SceneFigure.hide(character: Model)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		end
	end
end

function SceneFigure.show(character: Model)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
end

return SceneFigure
