--!strict
--[[
	RefereeReach: puts the suited referee's hands where the ceremony's clips meant them to be.

	WHY (2026-12-21). The referee's medal and handshake clips (CeremonyConfig) were made for the old "Fat" figure. The
	referee now wears his suit on the muscle body, whose shoulders are 0.4 studs higher and arms 0.35 shorter: the same
	turns would hold the medal over nobody's head and shake hands with the air. Re-made clips would have to be uploaded;
	instead, while a clip plays, each hand is led by an IKControl to the place and turn the old figure's hand had at that
	moment (RefereeReachConfig, measured in Studio). The arms then reach exactly as the clip was fitted, the held medal
	between the fists (MeetCeremony.gripOf), and the clip itself still moves the rest of him (the lean, the look).

	Looks only. It makes two attachments and IKControls on the referee and removes them again. IKControls made on the
	server show for every player.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local RefereeReachConfig = require(Config:WaitForChild("RefereeReachConfig"))

local RefereeReach = {}

local NAME = "RefereeReach"
-- (the elbows point out to the sides and a little down, as the old clips' did)
local ELBOW_POLE = Vector3.new(3, -1, 0.5)

export type Kind = "Medal" | "Shake"

--[[
	THE ARM'S JOINT LIMITS ARE LET GO WHILE A HAND IS LED (Studio 2026-12-21). The muscle body's arm joints carry
	BallSocketConstraints with limits (the wrist bends 30 degrees, the elbow twists 5 to 120), and an IKControl keeps to
	them: standing, the poses these leads need lie outside them, so the solver jumped between near answers every frame
	(the announcer's arm "violently glitching", user 2026-12-21; the hand 0.2 to 1.2 studs off). With them off it lands
	within 0.05. They only matter to physics, and the referee is anchored; stop() turns them back on.
]]
local FREED = "RefereeReachFreed"
-- Each lead counts itself on the figure, so an older lead ending late never undoes a newer one (the medal's tail
-- would otherwise take away the handshake's lead).
local RUN = "RefereeReachRun"
local function nextRun(figure: Model): number
	local run = ((figure:GetAttribute(RUN) :: number?) or 0) + 1
	figure:SetAttribute(RUN, run)
	return run
end
local function freeArm(figure: Model, side: string)
	for _, joint in ipairs({ "Shoulder", "Elbow", "Wrist" }) do
		local socket = figure:FindFirstChild(side .. joint .. "BallSocket", true)
		if socket and socket:IsA("BallSocketConstraint") and socket.Enabled then
			socket.Enabled = false
			socket:SetAttribute(FREED, true)
		end
	end
end

-- Whether `figure` needs it: a referee on the muscle body (the old figure's own clips fit him as they are).
function RefereeReach.needed(figure: Model?): boolean
	return figure ~= nil and figure:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true
end

-- How much nearer the lifter he stands for `kind` (studs): his arms are shorter.
function RefereeReach.nearer(figure: Model?, kind: Kind): number
	if not RefereeReach.needed(figure) then
		return 0
	end
	return if kind == "Medal" then RefereeReachConfig.MedalNearer else RefereeReachConfig.ShakeNearer
end

-- The old figure's wrist at `t` (seconds) in a measured path: from his floor point.
local function wristAt(path: { number }, t: number): CFrame
	local steps = #path // 6
	local u = math.clamp(t / RefereeReachConfig.StepSeconds, 0, steps - 1)
	local i = math.min(math.floor(u), steps - 2)
	local f = u - i
	local function frame(k: number): CFrame
		local o = k * 6
		local axis = Vector3.new(path[o + 4], path[o + 5], path[o + 6])
		local angle = axis.Magnitude
		local turn = if angle > 1e-6 then CFrame.fromAxisAngle(axis / angle, angle) else CFrame.identity
		return CFrame.new(path[o + 1], path[o + 2], path[o + 3]) * turn
	end
	return frame(i):Lerp(frame(i + 1), f)
end

-- The mirror image of a frame across his middle (x -> -x): the right hand's from the left's.
local function mirror(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

--[[
	Leads `figure`'s hands through `kind` while `track` plays (the lifter's weight class `classKg` picks the medal's
	path). Call right after the clip starts. Nothing unless he needs it (RefereeReach.needed).
]]
function RefereeReach.follow(figure: Model, kind: Kind, track: AnimationTrack?, classKg: number?)
	if not RefereeReach.needed(figure) then
		return
	end
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	local root = figure:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		return
	end
	RefereeReach.stop(figure)
	local path: { number }
	local sides: { string }
	if kind == "Medal" then
		local key = if classKg then tostring(math.floor(classKg + 0.5)) else "Default"
		path = RefereeReachConfig.Medal[key] or RefereeReachConfig.Medal.Default
		sides = { "Left", "Right" }
	else
		path = RefereeReachConfig.Shake
		sides = { "Right" }
	end
	local times = if kind == "Medal" then RefereeReachConfig.MedalTimes else RefereeReachConfig.ShakeTimes
	local standing = humanoid.HipHeight + root.Size.Y / 2
	type Arm = { control: IKControl, target: Attachment, wristInHand: CFrame, right: boolean }
	local arms: { Arm } = {}
	for _, side in ipairs(sides) do
		local upper = figure:FindFirstChild(side .. "UpperArm")
		local hand = figure:FindFirstChild(side .. "Hand")
		local wrist = hand and hand:FindFirstChild(side .. "WristRigAttachment")
		if not (upper and hand and hand:IsA("BasePart") and wrist and wrist:IsA("Attachment")) then
			continue
		end
		local target = Instance.new("Attachment")
		target.Name = NAME .. side
		target.Parent = root
		local pole = Instance.new("Attachment")
		pole.Name = NAME .. side .. "Elbow"
		pole.Position = Vector3.new(if side == "Left" then -ELBOW_POLE.X else ELBOW_POLE.X, ELBOW_POLE.Y, ELBOW_POLE.Z)
		pole.Parent = root
		local control = Instance.new("IKControl")
		control.Name = NAME .. side
		control.Type = Enum.IKControlType.Transform
		control.ChainRoot = upper
		control.EndEffector = hand
		control.Target = target
		control.Pole = pole
		control.Weight = 0
		control.Parent = humanoid
		freeArm(figure, side)
		table.insert(arms, { control = control, target = target, wristInHand = wrist.CFrame, right = side == "Right" })
	end
	local started = os.clock()
	local run = nextRun(figure)
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = if track and track.IsPlaying then track.TimePosition else os.clock() - started
		if figure:GetAttribute(RUN) ~= run then
			-- (a newer lead has taken his hands: it is not this one's to undo)
			connection:Disconnect()
			return
		end
		if figure.Parent == nil or t >= times[4] or (track and not track.IsPlaying and os.clock() - started > 0.5) then
			connection:Disconnect()
			RefereeReach.stop(figure)
			return
		end
		local w = if t <= times[1] then 0
			elseif t < times[2] then (t - times[1]) / (times[2] - times[1])
			elseif t <= times[3] then 1
			else (times[4] - t) / (times[4] - times[3])
		w = w * w * (3 - 2 * w)
		local wrist = wristAt(path, t)
		for _, arm in ipairs(arms) do
			if arm.control.Parent == nil then
				continue
			end
			-- (the medal's path is the left hand's: the right one is its mirror image; the shake's is the right hand's own)
			local mine = if kind == "Medal" and arm.right then mirror(wrist) else wrist
			-- the hand part where its wrist mark lies on the old figure's wrist, in the root's space (its centre is
			-- `standing` over the floor point)
			arm.target.CFrame = CFrame.new(0, -standing, 0) * mine * arm.wristInHand:Inverse()
			arm.control.Weight = w
		end
	end)
end

--[[
	THE ANNOUNCER'S MICROPHONE (Nationals opening, NationalsConfig.Opening.AnnounceAnimationId). Measured 2026-12-21: on
	the suited muscle body that clip held the microphone at eye level, half a head out to the side (head frame x 0.55 to
	0.98, y 0, z -0.35 to -0.98). While the microphone is up (MIC_UP seconds into the clip) the right hand is led so the
	microphone's head sits just in front of his mouth; the clip still moves his other hand and the rest of him. (A
	position-only lead left it 0.6 studs short under the chin: the hand is led to a whole place and turn, the turn the
	clip itself gives the hand in the head's space mid-speech, so the microphone stands tilted up at the mouth.)
]]
local MIC_NAME = "Microphone"
local MIC_HEAD = "AnnouncerMic_Head"
-- (where the microphone's head goes, in the head's own space: a little to his right, at the mouth, in front of the face)
local MIC_AT = Vector3.new(0.2, -0.32, -0.85)
-- (the hand's turn in the head's space, axis * angle: the clip's own at 7 s, measured 2026-12-21)
local MIC_HAND_TURN = Vector3.new(2.238, -1.311, 1.181)
-- (the clip's microphone is up from about 0.5 s to 11.5 s of its 12.3: fade in, hold, fade out)
local MIC_UP = { 0.15, 0.5, 11.4, 11.9 }

function RefereeReach.holdMic(figure: Model, track: AnimationTrack?)
	if not RefereeReach.needed(figure) then
		return
	end
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	local root = figure:FindFirstChild("HumanoidRootPart")
	local head = figure:FindFirstChild("Head")
	local upper = figure:FindFirstChild("RightUpperArm")
	local hand = figure:FindFirstChild("RightHand")
	local mic = figure:FindFirstChild(MIC_NAME)
	local micHead = mic and mic:FindFirstChild(MIC_HEAD, true)
	if not (humanoid and root and root:IsA("BasePart") and head and head:IsA("BasePart") and upper and hand
		and hand:IsA("BasePart") and micHead and micHead:IsA("BasePart")) then
		return
	end
	RefereeReach.stop(figure)
	-- the hand's place and turn that put the microphone's head (welded to the hand) on MIC_AT
	local turn = CFrame.fromAxisAngle(MIC_HAND_TURN.Unit, MIC_HAND_TURN.Magnitude)
	local micInHand = hand.CFrame:PointToObjectSpace(micHead.Position)
	local target = Instance.new("Attachment")
	target.Name = NAME .. "Mic"
	target.CFrame = CFrame.new(MIC_AT - turn:VectorToWorldSpace(micInHand)) * turn
	target.Parent = head
	local pole = Instance.new("Attachment")
	pole.Name = NAME .. "MicElbow"
	pole.Position = ELBOW_POLE
	pole.Parent = root
	local control = Instance.new("IKControl")
	control.Name = NAME .. "Mic"
	control.Type = Enum.IKControlType.Transform
	control.ChainRoot = upper
	control.EndEffector = hand
	control.Target = target
	control.Pole = pole
	control.Weight = 0
	control.Parent = humanoid
	freeArm(figure, "Right")
	local started = os.clock()
	local run = nextRun(figure)
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = if track and track.IsPlaying then track.TimePosition else os.clock() - started
		if figure:GetAttribute(RUN) ~= run then
			connection:Disconnect()
			return
		end
		if figure.Parent == nil or control.Parent == nil or t >= MIC_UP[4]
			or (track and not track.IsPlaying and os.clock() - started > 0.5) then
			connection:Disconnect()
			RefereeReach.stop(figure)
			return
		end
		local w = if t <= MIC_UP[1] then 0
			elseif t < MIC_UP[2] then (t - MIC_UP[1]) / (MIC_UP[2] - MIC_UP[1])
			elseif t <= MIC_UP[3] then 1
			else (MIC_UP[4] - t) / (MIC_UP[4] - MIC_UP[3])
		control.Weight = w * w * (3 - 2 * w)
	end)
end

-- Lets his hands go at once (the clip alone moves them again).
function RefereeReach.stop(figure: Model)
	nextRun(figure)
	local parents: { Instance? } = { figure:FindFirstChildOfClass("Humanoid"), figure:FindFirstChild("HumanoidRootPart"),
		figure:FindFirstChild("RightHand"), figure:FindFirstChild("Head") }
	for index = 1, 4 do
		local parent = parents[index]
		if parent then
			for _, child in ipairs(parent:GetChildren()) do
				if string.sub(child.Name, 1, #NAME) == NAME then
					child:Destroy()
				end
			end
		end
	end
	-- (the arms' joint limits back on: freeArm)
	for _, side in ipairs({ "Left", "Right" }) do
		for _, joint in ipairs({ "Shoulder", "Elbow", "Wrist" }) do
			local socket = figure:FindFirstChild(side .. joint .. "BallSocket", true)
			if socket and socket:IsA("BallSocketConstraint") and socket:GetAttribute(FREED) then
				socket.Enabled = true
				socket:SetAttribute(FREED, nil)
			end
		end
	end
end

return RefereeReach
