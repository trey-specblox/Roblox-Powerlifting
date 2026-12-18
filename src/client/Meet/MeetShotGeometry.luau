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

return MeetShotGeometry
