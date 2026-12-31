--!strict
--[[
	MuscleGearJoints: turns the helper joints of worn muscle-body gear (src/server/Economy/MuscleGear.luau).

	A helper joint is a Bone the server puts in one body piece (tag "MuscleGearHelper", attribute "MuscleGearHalfOf" =
	another piece of the same body). Every frame it is turned HALF as far as that other piece has turned against the
	piece it sits in: the half-turn hip, on which the singlet's under-seat and the top of each of its legs ride. It is
	what keeps the seat one smooth shape when the hips bend (art/scripts/muscle_singlet_fit_01.py).

	Looks only: nothing here is sent to the server, and every client does it for every body it can see. Two small
	CFrame steps per helper per frame; a body further away than FAR studs or behind the camera is left alone, and one beyond
	NEAR studs is turned every third frame (1,165 of these joints with 40 lifters: 2 ms a frame, 2026-12-30).
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "MuscleGearHelper"
local HALF_OF = "MuscleGearHalfOf"
-- A KNEECAP helper (knee sleeves, 2026-12-15) also carries a push (Vector3, in its piece's frame) and a bend range
-- (Vector2, radians): bent past the range's start it moves forward along the half-turned front, by all of the push
-- at the range's end, so a straight leg's sleeve stays straight and a deep bend's knee stays covered.
local PUSH = "MuscleGearPush"
local SHARE = "MuscleGearTurnShare" -- (how much of the turn: 0.5 when not set; knee sleeves add 0.25 and 0.75)
local PUSH_RANGE = "MuscleGearPushRange"
-- (a body whose pieces are given another size while it is looked at, Meet/BodySwell: where the helper sits now)
local AT = "MuscleGearAt"
local FAR = 150
local NEAR = 32

local MuscleGearJoints = {}

-- (`at`: the helper's place in its piece. The turn is written into the Bone's own CFrame about that place: the
--  Bone's Transform, the property meant for this, is cleared every frame by the body's animator, even for a Bone
--  no animation names: set in PreRender it read back as no turn at all, Studio 2026-12-09)
-- (its attributes are read once and when they change, and a joint that has not turned since is left alone: read anew every
--  frame for every body they were the client's most expensive script, measured 2026-12-24)
type Helper = { home: BasePart, of: BasePart, at: Vector3, share: number, push: Vector3?, range: Vector2?, last: CFrame?, turn: number }
local shared = 0
local helpers: { [Bone]: Helper } = {}
-- (a helper whose body pieces or attribute have not arrived yet: the tag can reach a client before them. Tried again
--  each frame until it resolves; found in Studio 2026-12-09, where the helpers stayed unturned)
local waiting: { [Bone]: boolean } = {}
local started = false

local function resolve(bone: Bone): boolean
	local home = bone.Parent
	local body = if home then home.Parent else nil
	local name = bone:GetAttribute(HALF_OF)
	local of = if body and typeof(name) == "string" then body:FindFirstChild(name) else nil
	if home and home:IsA("BasePart") and of and of:IsA("BasePart") then
		local helper: Helper = { home = home, of = of, at = bone.CFrame.Position, share = 0.5, push = nil, range = nil, last = nil, turn = 0 }
		shared += 1
		helper.turn = shared // 24 % 3 -- (a body's helpers come together: they are turned together)
		local first = helper.at
		local function read()
			local at = bone:GetAttribute(AT)
			helper.at = if typeof(at) == "Vector3" then at else first
			local share, push, range = bone:GetAttribute(SHARE), bone:GetAttribute(PUSH), bone:GetAttribute(PUSH_RANGE)
			helper.share = if typeof(share) == "number" then share else 0.5
			local pushes = typeof(push) == "Vector3" and typeof(range) == "Vector2" and range.Y > range.X
			helper.push, helper.range = if pushes then push else nil, if pushes then range else nil
			helper.last = nil
		end
		read()
		bone.AttributeChanged:Connect(read)
		helpers[bone] = helper
		return true
	end
	return false
end

local function add(instance: Instance)
	if instance:IsA("Bone") and not resolve(instance) then
		waiting[instance] = true
	end
end

function MuscleGearJoints.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance)
		helpers[instance :: any] = nil
		waiting[instance :: any] = nil
	end)
	for _, instance in ipairs(CollectionService:GetTagged(TAG)) do
		add(instance)
	end
	local frame = 0
	local turns: { [BasePart]: boolean } = {} -- (each body piece looked at once a frame, whatever hangs on it)
	RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
		frame += 1
		local third = frame % 3
		table.clear(turns)
		for bone in pairs(waiting) do
			if bone.Parent == nil or resolve(bone) then
				waiting[bone] = nil
			end
		end
		for bone, helper in pairs(helpers) do
			local home, of = helper.home, helper.of
			if home.Parent == nil or of.Parent == nil then
				helpers[bone] = nil
				continue
			end
			local on = turns[home]
			if on == nil then
				local way = home.Position - eye
				local away = way.Magnitude
				on = away < FAR and (away < 12 or way:Dot(look) > 0) and (away < NEAR or helper.turn == third)
				turns[home] = on
			end
			if on then
				local turn = home.CFrame:ToObjectSpace(of.CFrame).Rotation
				if helper.last and turn:FuzzyEq(helper.last, 5e-4) then
					continue
				end
				helper.last = turn
				local half = CFrame.identity:Lerp(turn, helper.share)
				local push, range = helper.push, helper.range
				if push and range then
					local _, angle = turn:ToAxisAngle()
					local out = math.clamp((math.abs(angle) - range.X) / (range.Y - range.X), 0, 1)
					bone.CFrame = CFrame.new(helper.at) * half * CFrame.new(push * out)
				else
					bone.CFrame = CFrame.new(helper.at) * half
				end
			end
		end
	end)
end

return MuscleGearJoints
