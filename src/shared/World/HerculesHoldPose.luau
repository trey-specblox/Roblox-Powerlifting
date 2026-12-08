--!strict
--[[
	HerculesHoldPose
	Shared / World

	Where the Hercules Hold's columns, chains and handles go (GAME_DESIGN §45), shared by the server (the first
	placement) and every client (HerculesHoldRigs moves them each frame), so both always agree.

	A rig's frame: its pivot is the middle of the stage's underside on the sand, -Z is its front (where the lifter
	faces), +X is its right. Each column stands on its hinge at x = side * hingeX (side -1 left, +1 right) and turns
	about the rig's Z axis through that hinge: 0 degrees upright, positive = leaning OUTWARD (away from the lifter).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HerculesHoldConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HerculesHoldConfig"))

local M = HerculesHoldConfig.Model

local HerculesHoldPose = {}

-- The hinge point of the `side` column in rig space (studs, already scaled).
function HerculesHoldPose.hinge(scale: number, side: number): Vector3
	return Vector3.new(side * M.hingeX, M.deckHeight + M.hingeUp, 0) * scale
end

--[[
	The column's pivot (bottom centre of its model) at `outwardDegrees`. `turn` is the extra turn about its own up axis
	that points its chain eye inward (0 or 180 degrees, found once from the model: HerculesHoldPose.eyeTurn).
]]
function HerculesHoldPose.column(rig: CFrame, scale: number, side: number, outwardDegrees: number, turn: number): CFrame
	local hinge = HerculesHoldPose.hinge(scale, side)
	local swing = CFrame.Angles(0, 0, -side * math.rad(outwardDegrees))
	local offset = Vector3.new(-side * M.plinthHalf, -M.hingeUp, 0) * scale
	return rig * CFrame.new(hinge) * swing * CFrame.new(offset) * CFrame.Angles(0, math.rad(turn), 0)
end

-- The chain eye's world position on a column whose pivot is at `columnPivot` (rig space x points inward at `side`).
function HerculesHoldPose.eye(columnPivot: CFrame, eyeLocal: Vector3): Vector3
	return columnPivot:PointToWorldSpace(eyeLocal)
end

--[[
	0 or 180: the turn that makes the column model's eye face inward on the `side` column. `eyeLocal` is the eye's
	position in the model's own pivot space (found once on a fresh copy).
]]
function HerculesHoldPose.eyeTurn(eyeLocal: Vector3, side: number): number
	-- Inward on the right column (+X side) is -X; on the left, +X.
	local inwardSign = -side
	return if (eyeLocal.X >= 0) == (inwardSign > 0) then 0 else 180
end

-- The lean at `elapsed` seconds into a hold: a slight V that wobbles a little more the longer it lasts.
function HerculesHoldPose.holdLean(elapsed: number, side: number): number
	local grow = math.clamp(elapsed / M.wobbleGrowSeconds, 0, 1)
	local wobble = M.wobbleDegrees * (0.35 + 0.65 * grow)
	return M.holdLeanDegrees + wobble * math.sin(elapsed * 2.1 + side * 1.3) + 0.4 * wobble * math.sin(elapsed * 5.3)
end

-- Where the lifter's root goes: the middle of the mat, facing the rig's front. `rootAbove` = hip height + half root.
function HerculesHoldPose.stand(rig: CFrame, scale: number, rootAbove: number): CFrame
	return rig * CFrame.new(0, M.deckHeight * scale + HerculesHoldConfig.StandUp + rootAbove, 0)
end

-- A part `length` long along its own X placed from `a` to `b` (the chain).
function HerculesHoldPose.between(a: Vector3, b: Vector3): CFrame
	local mid = (a + b) / 2
	local dir = b - a
	if dir.Magnitude < 1e-4 then
		return CFrame.new(mid)
	end
	local x = dir.Unit
	local up = if math.abs(x.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local z = x:Cross(up).Unit
	local y = z:Cross(x).Unit
	return CFrame.fromMatrix(mid, x, y, z)
end

return HerculesHoldPose
