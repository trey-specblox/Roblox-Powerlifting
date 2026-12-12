--!strict
--[[
	HerculesHoldRigs
	Client / World

	Moves the Hercules Hold's columns, chains and handles on every rig (GAME_DESIGN §45), from the rig's attributes
	the server sets (HerculesHold.luau): State, StartedAt, Scale and the Holder ObjectValue.

		Down     the columns lie fallen outward on the sandbags; each handle lies on the stage by its column, its chain
		         running up to the fallen column's eye.
		Rising   they swing up to standing (RiseSeconds, eased) as the holder takes the handles.
		Holding  a slight outward V that wobbles a little more the longer the hold lasts (the video); the handles sit
		         in the holder's fists, the chains run taut from them to the eyes.
		Falling  they tip out and drop onto the sandbags (FallSeconds, accelerating like a real fall); the handles go
		         back to the stage.

	Only rigs near the camera move (a few anchored parts each). Nothing here changes what the server decides.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HerculesHoldConfig = require(Shared:WaitForChild("Config"):WaitForChild("HerculesHoldConfig"))
local HerculesHoldPose = require(Shared:WaitForChild("World"):WaitForChild("HerculesHoldPose"))
local HandShapeConfig = require(Shared:WaitForChild("Config"):WaitForChild("HandShapeConfig"))

-- (user 2026-12-11, live game: "the handles are not in the hand but get put in random places") Where the holder's
-- fist really closes: on a muscle body the hand piece itself is hidden during the hold and its "Grip" shape shows,
-- welded at a place of its own that grows with the fist and the class, with its bar point (the BarPoint attribute, in
-- its own frame) where a bar sits in the fingers. The hand piece's middle, used before, missed that by a different
-- amount on every body. A body without the shape (the NPC, an old body) keeps the hand's middle.
local function gripPoint(holder: Instance, sideName: string, hand: BasePart): Vector3
	local shapes = holder:FindFirstChild(HandShapeConfig.FolderName)
	local part = if shapes then shapes:FindFirstChild(HandShapeConfig.Grip .. "_" .. sideName) else nil
	local point = if part then part:GetAttribute("BarPoint") else nil
	if part and part:IsA("BasePart") and typeof(point) == "Vector3" then
		return part.CFrame:PointToWorldSpace(point)
	end
	return hand.Position
end

local Cfg = HerculesHoldConfig
local M = Cfg.Model
local NEAR = 220 -- studs: rigs further from the camera stay as they are

local HerculesHoldRigs = {}

type Side = {
	side: number,
	column: Model?,
	turn: number,
	eyeLocal: Vector3,
	handle: Model?,
	chain: BasePart?,
	chainAxis: string, -- the chain mesh's long axis ("X" or "Z"), found from its size
	angle: number, -- the column's current outward angle
	handleCF: CFrame?, -- where the handle is now (eased back to the stage when let go)
}

type Rig = { model: Model, rigCF: CFrame, scale: number, sides: { Side }, fallFrom: number? }

local rigs: { [Model]: Rig } = {}

local function easeInOut(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function setup(model: Instance)
	if not model:IsA("Model") or rigs[model] then
		return
	end
	local base = model:WaitForChild("Base", 10) :: Model?
	if base == nil then
		return
	end
	local scale = (model:GetAttribute("Scale") :: number?) or 1
	local rig: Rig = { model = model, rigCF = base:GetPivot(), scale = scale, sides = {}, fallFrom = nil }
	for _, side in ipairs({ -1, 1 }) do
		local suffix = if side < 0 then "L" else "R"
		local column = model:WaitForChild("Column" .. suffix, 10) :: Model?
		local handle = model:WaitForChild("Handle" .. suffix, 10) :: Model?
		local chainModel = model:WaitForChild("Chain" .. suffix, 10) :: Model?
		local chain = if chainModel then chainModel:FindFirstChildWhichIsA("BasePart", true) else nil
		local chainAxis = if chain and chain.Size.Z > chain.Size.X then "Z" else "X"
		table.insert(rig.sides, {
			side = side,
			column = column,
			turn = if column then (column:GetAttribute("Turn") :: number?) or 0 else 0,
			eyeLocal = if column then (column:GetAttribute("EyeLocal") :: Vector3?) or Vector3.new(0, 5.5, 0)
				else Vector3.zero,
			handle = handle,
			chain = chain,
			chainAxis = chainAxis,
			angle = M.fallenDegrees,
			handleCF = nil,
		})
	end
	rigs[model] = rig
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			rigs[model] = nil
		end
	end)
end

-- Where a handle rests on the stage by its column (lying flat, its ring toward the column).
local function restCF(rig: Rig, side: number): CFrame
	local s = rig.scale
	local at = rig.rigCF * CFrame.new(side * (M.hingeX - 3.0) * s, M.deckHeight * s + 0.13 * s, -1.4 * s)
	-- the handle's own up axis (Y) lies along the stage toward the column
	return at * CFrame.Angles(0, 0, -side * math.rad(90))
end

local function update(rig: Rig, now: number)
	local model = rig.model
	local state = model:GetAttribute("State")
	local startedAt = (model:GetAttribute("StartedAt") :: number?) or 0
	local elapsed = math.max(now - startedAt, 0)
	local holderValue = model:FindFirstChild("Holder") :: ObjectValue?
	local holder = if holderValue then holderValue.Value :: Model? else nil
	local s = rig.scale

	for _, sd in ipairs(rig.sides) do
		local target: number
		if state == "Rising" then
			target = M.fallenDegrees + (M.holdLeanDegrees - M.fallenDegrees) * easeInOut(elapsed / Cfg.RiseSeconds)
		elseif state == "Holding" then
			target = HerculesHoldPose.holdLean(elapsed, sd.side)
		elseif state == "Falling" then
			if rig.fallFrom == nil then
				rig.fallFrom = sd.angle
			end
			local t = math.clamp(elapsed / Cfg.FallSeconds, 0, 1)
			local from = rig.fallFrom :: number
			target = from + (M.fallenDegrees - from) * (t * t) -- speeding up, like falling
		else
			target = M.fallenDegrees
		end
		if state ~= "Falling" then
			rig.fallFrom = nil
		end
		sd.angle = target

		local pivot = HerculesHoldPose.column(rig.rigCF, s, sd.side, sd.angle, sd.turn)
		if sd.column then
			sd.column:PivotTo(pivot)
		end
		local eye = pivot:PointToWorldSpace(sd.eyeLocal) -- (EyeLocal was measured on the scaled copy)

		-- The handle: in the holder's fist while rising or holding, else back on the stage.
		local hand = if holder and (state == "Rising" or state == "Holding")
			then holder:FindFirstChild(if sd.side < 0 then "LeftHand" else "RightHand") :: BasePart?
			else nil
		local wanted: CFrame
		if hand and holder then
			local fist = gripPoint(holder, if sd.side < 0 then "Left" else "Right", hand)
			local up = (eye - fist)
			up = if up.Magnitude > 1e-3 then up.Unit else Vector3.yAxis
			local look = hand.CFrame.LookVector
			local right = look:Cross(up)
			if right.Magnitude < 1e-3 then
				right = Vector3.xAxis
			end
			right = right.Unit
			local back = right:Cross(up).Unit
			-- the grip's middle (0.49 above the handle's pivot, its bottom) in the fist
			wanted = CFrame.fromMatrix(fist - up * 0.49 * s, right, up, back)
			sd.handleCF = wanted
		else
			local rest = restCF(rig, sd.side)
			local current = sd.handleCF
			if current == nil or (current.Position - rest.Position).Magnitude < 0.02 then
				wanted = rest
			else
				wanted = current:Lerp(rest, 0.12)
			end
			sd.handleCF = wanted
		end
		if sd.handle then
			sd.handle:PivotTo(wanted)
		end
		-- The chain: from the handle's ring (1.06 above its pivot) to the column's eye, stretched to fit.
		if sd.chain then
			local ring = wanted:PointToWorldSpace(Vector3.new(0, 1.06 * s, 0))
			local length = math.max((eye - ring).Magnitude, 0.2)
			local size = sd.chain.Size
			local along = HerculesHoldPose.between(ring, eye)
			if sd.chainAxis == "Z" then
				sd.chain.Size = Vector3.new(size.X, size.Y, length)
				sd.chain.CFrame = along * CFrame.Angles(0, math.rad(90), 0)
			else
				sd.chain.Size = Vector3.new(length, size.Y, size.Z)
				sd.chain.CFrame = along
			end
		end
	end
end

function HerculesHoldRigs.start()
	for _, model in ipairs(CollectionService:GetTagged(Cfg.RigTag)) do
		task.spawn(setup, model)
	end
	CollectionService:GetInstanceAddedSignal(Cfg.RigTag):Connect(function(model)
		task.spawn(setup, model)
	end)
	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local eyeAt = camera.CFrame.Position
		for _, rig in pairs(rigs) do
			if (rig.rigCF.Position - eyeAt).Magnitude < NEAR * rig.scale then
				update(rig, now)
			end
		end
	end)
end

return HerculesHoldRigs
