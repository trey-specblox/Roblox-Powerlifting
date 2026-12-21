--!strict
--[[
	MeetShotGeometry
	Client / Meet

	Checks the meet cameras (MeetRitualShot, MeetLiftMoment) make where rays can't help:
	  - your coach's copy on your screen (MeetCoachLook) can't be hit by rays;
	  - the racks' stand pieces (the gantry, its screen, the chalk bowl) are decoration with CanQuery off, so rays pass
	    through them too: a camera ended up inside the screen's frame (a black cut) and inside the chalk bowl (Studio
	    2026-12-18).
	So these work from each part's own box (a little bigger than a rounded mesh: careful, never too lax).

	PERFORMANCE: `solidNear` looks through the whole world once; the cameras call it once per ritual / walk out, only
	for a big coach (MeetCoachLook.sizeFactor > 1). The line checks are a few dozen boxes per call.
]]

local Workspace = game:GetService("Workspace")

local MeetShotGeometry = {}

-- A part this see-through, or this small, doesn't count.
local CLEAR_PART = 0.9
local SMALL_PART = 0.4

local function counts(piece: Instance): boolean
	return piece:IsA("BasePart") and piece.Transparency < CLEAR_PART and piece.Size.Magnitude > SMALL_PART
end

-- Whether the line from `a` to `b` passes through any of `pieces` (each part's own box).
function MeetShotGeometry.lineHitsParts(pieces: { Instance }, a: Vector3, b: Vector3): boolean
	for _, piece in ipairs(pieces) do
		if counts(piece) then
			local box = piece :: BasePart
			local la, lb = box.CFrame:PointToObjectSpace(a), box.CFrame:PointToObjectSpace(b)
			local half = box.Size / 2
			local t0, t1 = 0, 1
			local d = lb - la
			local hit = true
			for _, axis in ipairs({ "X", "Y", "Z" }) do
				local p0, dd, h = (la :: any)[axis], (d :: any)[axis], (half :: any)[axis]
				if math.abs(dd) < 1e-6 then
					if math.abs(p0) > h then
						hit = false
						break
					end
				else
					local e0, e1 = (-h - p0) / dd, (h - p0) / dd
					if e0 > e1 then
						e0, e1 = e1, e0
					end
					t0, t1 = math.max(t0, e0), math.min(t1, e1)
					if t0 > t1 then
						hit = false
						break
					end
				end
			end
			if hit then
				return true
			end
		end
	end
	return false
end

-- Whether the line from `a` to `b` passes through any visible part of `model`.
function MeetShotGeometry.lineHits(model: Model, a: Vector3, b: Vector3): boolean
	return MeetShotGeometry.lineHitsParts(model:GetDescendants(), a, b)
end

-- Whether `point` is inside any of `pieces` (each box grown by `pad` all round).
function MeetShotGeometry.insideAny(pieces: { BasePart }, point: Vector3, pad: number): boolean
	for _, piece in ipairs(pieces) do
		local inside = piece.CFrame:PointToObjectSpace(point)
		local half = piece.Size / 2 + Vector3.one * pad
		if math.abs(inside.X) <= half.X and math.abs(inside.Y) <= half.Y and math.abs(inside.Z) <= half.Z then
			return true
		end
	end
	return false
end

-- The solid-looking parts within `reach` studs (sideways) of `centre` that stand above `floorY`: not on anyone's body
-- (characters, figures, their accessories), not huge (the arena's own shell).
function MeetShotGeometry.solidNear(centre: Vector3, reach: number, floorY: number): { BasePart }
	local found: { BasePart } = {}
	for _, piece in ipairs(Workspace:GetDescendants()) do
		if counts(piece) then
			local box = piece :: BasePart
			local offset = box.Position - centre
			local away = Vector3.new(offset.X, 0, offset.Z).Magnitude - math.max(box.Size.X, box.Size.Z) / 2
			if away < reach and box.Position.Y + box.Size.Y / 2 > floorY and box.Size.Magnitude < 80
				and box:FindFirstAncestorWhichIsA("Accessory") == nil then
				local owner = box:FindFirstAncestorOfClass("Model")
				local onBody = owner ~= nil and (owner:FindFirstChildOfClass("Humanoid") ~= nil
					or (owner.Parent ~= nil and owner.Parent:FindFirstChildOfClass("Humanoid") ~= nil))
				if not onBody then
					table.insert(found, box)
				end
			end
		end
	end
	return found
end

--[[
	FRAMING FROM WHAT A SHOT MUST SHOW (first made for the ritual's big coach, MeetRitualShot, 2026-12-18; shared since
	2026-12-19 with the Nationals opening, NationalsOpeningScene). A shot lists its `keys` (the heads, crown to chin); from
	a chosen way back the camera goes exactly as far back as it takes to fit all of them inside the frame's safe part.
]]

-- NEVER Model:GetBoundingBox on a body: a coach's fitted clothes (Outfit.MuscleSinglet, made in body space) report a
-- position thousands of studs away while drawn on him, so the box came out 2,344 studs wide (Benchamin, Studio
-- 2026-12-19: the Nationals opening stood him 1,175 studs off and filmed the sky). These read the body's own parts.
local BODY_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
	"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
MeetShotGeometry.BodyParts = BODY_PARTS

-- Each body's box as last given (bodyBox: steadied against the limbs' own movement).
type SteadyBox = { middle: Vector3, size: Vector3, at: number }
local steadyBoxes: { [Model]: SteadyBox } = setmetatable({}, { __mode = "k" }) :: any
local STEADY_SECONDS = 1.2 -- how slowly the box follows the moving limbs
local STEADY_FORGET = 1.5 -- a body not looked at for this long starts fresh

-- The box round `model`'s body (its R15 parts), turned as its root part: (its middle and turn, its size: X across, Y up,
-- Z front to back), or nil when it has none. Instead of Model:GetBoundingBox for anyone with a body.
function MeetShotGeometry.bodyBox(model: Model?): (CFrame?, Vector3?)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if model == nil or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	local frame = root.CFrame
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, name in ipairs(BODY_PARTS) do
		local piece = model:FindFirstChild(name)
		if piece and piece:IsA("BasePart") then
			local half = piece.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local q = frame:PointToObjectSpace(piece.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						low, high = low:Min(q), high:Max(q)
					end
				end
			end
		end
	end
	if low.X > high.X then
		return nil, nil
	end
	-- STEADIED (user 2026-12-20, at a Local meet: "while waiting for the weight to be picked, i notice the camera keeps
	-- moving like slightly and its weird" and "every movement the user does the camera is jerking and the lifter isnt
	-- even the centered"): the box was read from the arms and legs as they move this frame, so every chalk clap and step
	-- moved the shots framed from it. The box's middle and size (in the root's own space) now follow the moving limbs
	-- slowly (STEADY_SECONDS), so the camera holds still while the body animates and still settles on a real change
	-- (sitting to standing, a new body) within a second or two. The root itself is followed exactly.
	local middle, size = (low + high) / 2, high - low
	local now = os.clock()
	local kept = steadyBoxes[model :: Model]
	if kept == nil or now - kept.at > STEADY_FORGET then
		kept = { middle = middle, size = size, at = now }
		steadyBoxes[model :: Model] = kept
	else
		local k = 1 - math.exp(-(now - kept.at) / STEADY_SECONDS)
		kept.middle = kept.middle:Lerp(middle, k)
		kept.size = kept.size:Lerp(size, k)
		kept.at = now
	end
	return frame * CFrame.new(kept.middle), kept.size
end

-- The size of `model`'s body (bodyBox), or nil.
function MeetShotGeometry.bodySize(model: Model?): Vector3?
	local _, size = MeetShotGeometry.bodyBox(model)
	return size
end

-- The top (crown, hair and headbands included) and bottom (chin, a little of the neck) of `model`'s head.
function MeetShotGeometry.headKeys(model: Model?): { Vector3 }
	local head = model and model:FindFirstChild("Head")
	if model == nil or head == nil or not head:IsA("BasePart") then
		return {}
	end
	local top = head.Position.Y + head.Size.Y * 0.55
	-- (his own hair and headband, the visible pieces round his head: Squatavious's spikes stand well above it; never
	-- higher than 1.6 heads above, so a raised hand or a far-off piece doesn't count)
	local near = head.Size.Magnitude * 1.4
	local highest = top + head.Size.Y * 1.6
	for _, piece in ipairs(model:GetDescendants()) do
		if piece:IsA("BasePart") and piece ~= head and piece.Transparency < 0.9
			and (piece.Position - head.Position).Magnitude < near then
			top = math.max(top, math.min(piece.Position.Y + piece.Size.Y / 2, highest))
		end
	end
	return {
		Vector3.new(head.Position.X, top + 0.2, head.Position.Z),
		head.Position - Vector3.yAxis * (head.Size.Y * 0.5 + 0.35),
	}
end

--[[
	Where a camera looking back along `way` (a unit vector, from the subject to the camera) aims, and how far back it must
	be to show all of `keys` inside the frame's safe part: `shareX` of the half width, `shareY` of the half height that is
	left between the black bars (`barShare` of the screen each), at the end of a push in by `pushIn` of the distance; never
	nearer than `least`.
]]
function MeetShotGeometry.frameKeys(keys: { Vector3 }, way: Vector3, fieldOfView: number, least: number, shareX: number,
	shareY: number, barShare: number, pushIn: number): (Vector3, number)
	local viewport = Workspace.CurrentCamera.ViewportSize
	local tanV = math.tan(math.rad(fieldOfView) / 2)
	local tanH = tanV * viewport.X / math.max(viewport.Y, 1)
	local limitX = tanH * shareX
	local limitY = tanV * (1 - 2 * barShare) * shareY
	local centre = Vector3.zero
	for _, key in ipairs(keys) do
		centre += key
	end
	centre /= math.max(#keys, 1)
	local frame = CFrame.lookAt(centre + way, centre)
	local right, up = frame.RightVector, frame.UpVector
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, key in ipairs(keys) do
		local q = key - centre
		minX, maxX = math.min(minX, q:Dot(right)), math.max(maxX, q:Dot(right))
		minY, maxY = math.min(minY, q:Dot(up)), math.max(maxY, q:Dot(up))
	end
	local look = centre + right * (minX + maxX) / 2 + up * (minY + maxY) / 2
	local need = 0
	for _, key in ipairs(keys) do
		local q = key - look
		local toward = q:Dot(way)
		need = math.max(need, toward + math.abs(q:Dot(right)) / limitX, toward + math.abs(q:Dot(up)) / limitY)
	end
	return look, math.max(need / (1 - pushIn), least)
end

-- From what a shot frames, the way back to the camera: `flatWay` turned `degrees` round, raised by `pitch` (radians).
function MeetShotGeometry.wayBack(flatWay: Vector3, degrees: number, pitch: number): Vector3
	local turned = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(flatWay)
	return (turned * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
end

return MeetShotGeometry
