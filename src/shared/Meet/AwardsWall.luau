--!strict
--[[
	AwardsWall
	Shared / Meet

	The big wall behind the podium (LocalMeetVenue.awardsStage) is decor, so rays go straight through it. Studio
	2026-12-21, Nationals: the end scene's camera stood behind it (the coach was a hand sticking out past its end) and the
	coach walked off through it. AwardsWall.hit says how far along a line it stands in the way, worked out from its box;
	the end scene asks it beside its raycasts (client MeetEndScene: the camera; server MeetEndScene: his walk away).

	PERFORMANCE: a few sums per wall that is up (one per hall during its awards).
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local AwardsWall = {}

-- LocalMeetVenue puts this on every hall's wall; only those standing in the world count.
AwardsWall.Tag = "AwardsWall"
local REACH = 60 -- farther walls are another hall's

-- How far from `from` along `along` the nearest awards' wall is, or nil when none is in the way.
function AwardsWall.hit(from: Vector3, along: Vector3): number?
	local nearest: number? = nil
	for _, wall in ipairs(CollectionService:GetTagged(AwardsWall.Tag)) do
		if not wall:IsA("BasePart") or not wall:IsDescendantOf(Workspace) or (wall.Position - from).Magnitude > REACH then
			continue
		end
		local start = wall.CFrame:PointToObjectSpace(from)
		local way = wall.CFrame:VectorToObjectSpace(along)
		local half = wall.Size / 2
		local enter, leave = 0, 1
		for _, axis in ipairs({ "X", "Y", "Z" }) do
			local p, d, h = (start :: any)[axis], (way :: any)[axis], (half :: any)[axis]
			if math.abs(d) < 1e-6 then
				if math.abs(p) > h then
					leave = -1
				end
			else
				local a, b = (-h - p) / d, (h - p) / d
				enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
			end
		end
		if enter <= leave then
			local at = enter * along.Magnitude
			nearest = if nearest then math.min(nearest, at) else at
		end
	end
	return nearest
end

-- The nearer of a raycast's distance (nil: nothing) and the wall's.
function AwardsWall.nearer(solid: number?, from: Vector3, along: Vector3): number?
	local wall = AwardsWall.hit(from, along)
	return if solid and wall then math.min(solid, wall) else solid or wall
end

return AwardsWall
