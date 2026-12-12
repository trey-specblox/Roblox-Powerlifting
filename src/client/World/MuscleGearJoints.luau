--!strict
--[[
	MuscleGearJoints: turns the helper joints of worn muscle-body gear (src/server/Economy/MuscleGear.luau).

	A helper joint is a Bone the server puts in one body piece (tag "MuscleGearHelper", attribute "MuscleGearHalfOf" =
	another piece of the same body). Every frame it is turned HALF as far as that other piece has turned against the
	piece it sits in: the half-turn hip, on which the singlet's under-seat and the top of each of its legs ride. It is
	what keeps the seat one smooth shape when the hips bend (art/scripts/muscle_singlet_fit_01.py).

	Looks only: nothing here is sent to the server, and every client does it for every body it can see. Two small
	CFrame steps per helper per frame; a body further away than FAR studs is left alone.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "MuscleGearHelper"
local HALF_OF = "MuscleGearHalfOf"
local FAR = 220

local MuscleGearJoints = {}

-- (`at`: the helper's place in its piece. The turn is written into the Bone's own CFrame about that place: the
--  Bone's Transform, the property meant for this, is cleared every frame by the body's animator, even for a Bone
--  no animation names: set in PreRender it read back as no turn at all, Studio 2026-12-09)
type Helper = { home: BasePart, of: BasePart, at: Vector3 }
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
		helpers[bone] = { home = home, of = of, at = bone.CFrame.Position }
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
	RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for bone in pairs(waiting) do
			if bone.Parent == nil or resolve(bone) then
				waiting[bone] = nil
			end
		end
		for bone, helper in pairs(helpers) do
			local home, of = helper.home, helper.of
			if home.Parent == nil or of.Parent == nil then
				helpers[bone] = nil
			elseif (home.Position - eye).Magnitude < FAR then
				bone.CFrame = CFrame.new(helper.at) * CFrame.identity:Lerp(home.CFrame:ToObjectSpace(of.CFrame).Rotation, 0.5)
			end
		end
	end)
end

return MuscleGearJoints
