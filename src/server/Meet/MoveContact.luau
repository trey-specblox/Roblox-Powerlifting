--!strict
--[[
	MoveContact: puts a lifter's hands on their OWN head when a move calls for it.

	WHY (user 2026-12-10, on the muscle body's hands-on-head reaction in Studio: "the hands are not on top of the head").
	An animation is solved for a body, and every body's Head part is the same 1.2 stud box. But a player's head is what
	they wear on it: hair, a hat, a whole mask. The test avatar's bird head and cap were 1.8 across and reached 0.6
	above the Head part, so hands placed on the bare head sat on its brow. No animation file can know that.

	WHAT IT DOES. While a move with a head contact plays (MoveContactConfig), each hand is steered by an IKControl
	onto a point on the lifter's real head: the Head part together with everything attached to it. The hand lies
	flat on the curve of the head, fingers toward the top, as near the top as that arm can reach: on a bare head that
	is the top itself, on a big hat the upper side of it. A head too big even for that is left to the animation. The
	elbows point out to the sides, clear of the face. Both hands use the same measurements, so they sit level.
	The points ride on the Head, so the hands stay on it while the head looks up, drops and shakes. The steering fades
	in and out with the move's own timing. IKControls made on the server show for every player.

	Looks only. It reads the character, makes four attachments and two IKControls on it, and removes them again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local MoveContactConfig = require(Config:WaitForChild("MoveContactConfig"))
local MuscleMoveAnimations = require(Config:WaitForChild("MuscleMoveAnimations"))

local MoveContact = {}

local NAME = "MoveContact"
local REACH_SHARE = 0.97 -- of the straight arm: the elbow keeps a little bend
local OFF = 0.07 -- the hand's middle off the head's surface (half the hand's thickness)
local TOP_FROM, SIDE_TO = 30, 95 -- degrees from straight up: the nearest the top a hand goes (the two leave room), the lowest
local OVER = 28 -- degrees further up the curve the fingers lie
local ELBOWS = Vector3.new(4, 0.6, -0.4) -- where the elbows point, from the shoulder (the right one; studs)

local running: { [Model]: number } = {}

-- Where `side`'s arm starts, in the Head's space with the body straight (read from the joints, not from the pose of the
-- moment), how far its wrist reaches, and where the wrist is on the hand.
local function armOf(character: Model, side: string): (Vector3?, number, Vector3)
	local function ends(name: string): (CFrame?, CFrame?)
		local joint = character:FindFirstChild(name, true)
		if joint and joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			return joint.Attachment0.CFrame, joint.Attachment1.CFrame
		elseif joint and joint:IsA("Motor6D") then
			return joint.C0, joint.C1
		end
		return nil, nil
	end
	local neck, neckOnHead = ends("Neck")
	local shoulder, shoulderOnArm = ends(side .. "Shoulder")
	local elbow, elbowOnFore = ends(side .. "Elbow")
	local wrist, wristOnHand = ends(side .. "Wrist")
	if not (neck and neckOnHead and shoulder and shoulderOnArm and elbow and elbowOnFore and wrist and wristOnHand) then
		return nil, 0, Vector3.zero
	end
	local from = (neckOnHead * neck:Inverse() * shoulder).Position
	local reach = (elbow.Position - shoulderOnArm.Position).Magnitude + (wrist.Position - elbowOnFore.Position).Magnitude
	return from, reach * REACH_SHARE, wristOnHand.Position
end

-- The head as it looks, in the Head's space: a box round the Head part and every accessory hung on one of its attachments,
-- and the round shape filling each accessory's own box.
type Round = { centre: Vector3, half: Vector3 }
local function headBox(character: Model, head: BasePart): (Vector3, Vector3, { Round })
	local lo, hi = -head.Size / 2, head.Size / 2
	local worn: { Round } = {}
	local own: { [string]: boolean } = {}
	for _, child in ipairs(head:GetChildren()) do
		if child:IsA("Attachment") then
			own[child.Name] = true
		end
	end
	for _, item in ipairs(character:GetDescendants()) do
		local handle = if item:IsA("Accessory") then item:FindFirstChild("Handle") else nil
		if handle and handle:IsA("BasePart") then
			local onHead = false
			for _, child in ipairs(handle:GetChildren()) do
				if child:IsA("Attachment") and own[child.Name] then
					onHead = true
				end
			end
			if onHead then
				local itsLo, itsHi = Vector3.one * math.huge, -Vector3.one * math.huge
				local at, half = head.CFrame:ToObjectSpace(handle.CFrame), handle.Size / 2
				for x = -1, 1, 2 do
					for y = -1, 1, 2 do
						for z = -1, 1, 2 do
							local p = at * Vector3.new(half.X * x, half.Y * y, half.Z * z)
							itsLo, itsHi = itsLo:Min(p), itsHi:Max(p)
						end
					end
				end
				lo, hi = lo:Min(itsLo), hi:Max(itsHi)
				table.insert(worn, { centre = (itsLo + itsHi) / 2, half = (itsHi - itsLo) / 2 })
			end
		end
	end
	return lo, hi, worn
end

-- The hand part's turn (in the Head's space) with its palm facing `palm` and its fingers pointing `fingers`. At rest a
-- hand hangs palm-in: palm +X on the left hand and -X on the right, fingers -Y.
local function handFacing(side: string, at: Vector3, palm: Vector3, fingers: Vector3): CFrame
	local f = fingers.Unit
	local p = (palm - f * palm:Dot(f)).Unit
	local x = if side == "Left" then p else -p
	local y = -f
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- Where `side`'s hand goes on the head, in the Head's space, or nil (out of the arm's reach altogether): the first place
-- from near the top down the side that the arm can reach. `from`, `reach`, `wrist`: armOf.
local function spot(head: BasePart, side: string, lo: Vector3, hi: Vector3, worn: { Round }, from: Vector3, reach: number,
	wrist: Vector3): CFrame?
	-- (a character looking down -Z has its right at +X: the left hand's side of the head is -X)
	local sx = if side == "Left" then -1 else 1
	local middle = Vector3.new(0, (lo.Y + hi.Y) / 2, math.clamp((lo.Z + hi.Z) / 2, -0.1, 0.1))
	local wide, tall = math.max(hi.X, -lo.X), (hi.Y - lo.Y) / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { head }
	for degrees = TOP_FROM, SIDE_TO, 5 do
		local a = math.rad(degrees)
		local out = Vector3.new(sx * wide * math.sin(a), tall * math.cos(a), 0)
		-- (the bare head's real surface along that line, or what is worn on it if that is further out. Roblox knows a hat
		--  only as a box, whose corners stand well off it, so each worn thing counts as the round shape that fills its box)
		local away = out.Unit
		local hit = workspace:Raycast(head.CFrame:PointToWorldSpace(middle + away * 4), head.CFrame:VectorToWorldSpace(away * -4), params)
		local far = if hit then 4 - hit.Distance else out.Magnitude
		for _, round in ipairs(worn) do
			local m, d = (middle - round.centre) / round.half, away / round.half
			local dd, md = d:Dot(d), m:Dot(d)
			local under = md * md - dd * (m:Dot(m) - 1)
			if under > 0 then
				far = math.max(far, (math.sqrt(under) - md) / dd)
			end
		end
		local surface = middle + away * far
		local function facing(angle: number): Vector3
			return Vector3.new(sx * math.sin(angle) / wide, math.cos(angle) / tall, 0).Unit
		end
		-- (palm down on it, fingers up the curve toward the top and a little back. The hand is stiff and the head curves
		--  away under its fingers, so it is turned for the place they lie, OVER further up, not for its middle)
		local normal = facing(math.max(0, a - math.rad(OVER)))
		local at = handFacing(side, surface + facing(a) * OFF, -normal, Vector3.new(-sx * normal.Y, math.abs(normal.X), 0.3))
		if (at * wrist - from).Magnitude <= reach then
			return at
		end
	end
	return nil
end

-- A character's wrists are held to a 30 degree bend, and a hand flat on a head needs more (the animations themselves bend
-- past it; only the IKControl minds). The limit is off while the hands are on the head and back on afterwards.
local LIMIT_OFF = "MoveContactLimitOff"
local function freeWrist(character: Model, side: string)
	local socket = character:FindFirstChild(side .. "WristBallSocket", true)
	if socket and socket:IsA("BallSocketConstraint") and socket.LimitsEnabled then
		socket.LimitsEnabled = false
		socket:SetAttribute(LIMIT_OFF, true)
	end
end

local function clear(character: Model)
	for _, side in ipairs({ "Left", "Right" }) do
		local socket = character:FindFirstChild(side .. "WristBallSocket", true)
		if socket and socket:IsA("BallSocketConstraint") and socket:GetAttribute(LIMIT_OFF) then
			socket.LimitsEnabled = true
			socket:SetAttribute(LIMIT_OFF, nil)
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	for _, parent in ipairs({ humanoid :: Instance?, head, character:FindFirstChild("UpperTorso") }) do
		if parent then
			for _, child in ipairs(parent:GetChildren()) do
				if string.sub(child.Name, 1, #NAME) == NAME then
					child:Destroy()
				end
			end
		end
	end
end

--[[
	Call when `track` (the animation `animationId`, the original the configs name) has started on `character`. Does
	nothing unless the character is a muscle body, the move has a head contact and this body's version of the move
	keeps it (a body with its own variant of the move, like the biggest arms' arms-wide reaction, has none).
]]
function MoveContact.start(character: Model, animationId: string, track: AnimationTrack)
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return
	end
	local move = MuscleMoveAnimations.moveOf(animationId)
	local contacts = if move then MoveContactConfig.Moves[move] else nil
	if move == nil or contacts == nil or MuscleMoveAnimations.variantOf(character, move) ~= nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not (humanoid and head and head:IsA("BasePart")) then
		return
	end
	clear(character)
	local lo, hi, worn = headBox(character, head)
	local controls: { [string]: IKControl } = {}
	local torso = character:FindFirstChild("UpperTorso")
	for _, side in ipairs({ "Left", "Right" }) do
		local from, reach, wrist = armOf(character, side)
		local at = if from then spot(head, side, lo, hi, worn, from, reach, wrist) else nil
		local upper, hand = character:FindFirstChild(side .. "UpperArm"), character:FindFirstChild(side .. "Hand")
		local used = false
		for _, contact in ipairs(contacts) do
			used = used or contact.side == nil or contact.side == side
		end
		if used and at and upper and hand and torso then
			local target = Instance.new("Attachment")
			target.Name = NAME .. side
			target.CFrame = at
			target.Parent = head
			local control = Instance.new("IKControl")
			control.Name = NAME .. side
			control.Type = Enum.IKControlType.Transform
			control.ChainRoot = upper
			control.EndEffector = hand
			control.Target = target
			local pole = Instance.new("Attachment")
			pole.Name = NAME .. side .. "Elbow"
			pole.Position = Vector3.new(if side == "Left" then -ELBOWS.X else ELBOWS.X, ELBOWS.Y, ELBOWS.Z)
			pole.Parent = torso
			control.Pole = pole
			freeWrist(character, side)
			control.Weight = 0
			control.Parent = humanoid
			controls[side] = control
		end
	end
	if next(controls) == nil then
		clear(character)
		return
	end
	local token = (running[character] or 0) + 1
	running[character] = token
	local started = os.clock()
	local last = 0
	for _, contact in ipairs(contacts) do
		last = math.max(last, contact.out)
	end
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		-- (the track's own clock while it plays, so the hands follow a celebration that is slowed or held)
		local t = if track.IsPlaying then track.TimePosition else os.clock() - started
		local over = running[character] ~= token or character.Parent == nil or t >= last
			or (not track.IsPlaying and os.clock() - started > 0.5)
		if over then
			connection:Disconnect()
			if running[character] == token then
				running[character] = nil
				clear(character)
			end
			return
		end
		for side, control in pairs(controls) do
			local most = 0
			for _, contact in ipairs(contacts) do
				if contact.side == nil or contact.side == side then
					local w = if t <= contact.from or t >= contact.out then 0
						elseif t < contact.full then (t - contact.from) / (contact.full - contact.from)
						elseif t <= contact.hold then 1
						else (contact.out - t) / (contact.out - contact.hold)
					most = math.max(most, w * w * (3 - 2 * w))
				end
			end
			control.Weight = most
		end
	end)
end

return MoveContact
