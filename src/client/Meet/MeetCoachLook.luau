--!strict
--[[
	MeetCoachLook
	Client / Meet

	YOUR CHOSEN COACH AT YOUR MEETS (GAME_DESIGN §40.5; user 2026-11-24: "Let's do show your chosen coach at meets", then
	"Yes work on that" for their own bodies; 2026-11-23: "Client based as in only the user can see their own coach
	talking to them"). Every platform has one coach figure the server builds and walks (out behind the lifter, the chalk,
	the back slaps), and its name tag and speech bubble are already moved into the lifter's own screen
	(LocalMeetVenue.staffFor). On THIS player's screen only, that coach becomes the coach they chose:

	  - a lift coach (Squatavious, Benchamin, Sumo): the platform's coach is hidden here and a copy of the chosen coach
	    (his own body and clothes: CoachingConfig.FiguresFolder, built by CoachingService) stands in his place and copies
	    every move he makes, joint by joint, each frame, at his own hip height (Squatavious is short, Sumo long-legged).
	    The name tag and speech bubble sit over the copy, the clipboard shows and hides with the real one's.
	  - the gym owner (everyone's free basic coach): the tag says GYM OWNER and, since 2026-12-01, his own figure (the
	    user's coach: CoachingConfig.Owner.body) stands in the same way.
	  - (no figure yet in storage: the old look, the coach in the chosen coach's colours)

	Everyone else keeps seeing the gym's own coach. MeetChalkShot puts the chalk puffs on the copy's hands (shownAs).

	Display only: who the active coach is comes from the server (CoachingRemotes.GET); the server's coach still does the
	walking and the animating, the copy only follows it.

	PERFORMANCE: one extra figure, only during your own meet; each frame 14 joint copies and one root move (and for
	Squatavious, a look at the platform coach's playing animations for the jump).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("QuestConfig"))
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local CoachingConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachingConfig"))
local CoachingRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("CoachingRemotes"))

local MeetCoachLook = {}

-- The meet coach's own shirt colour (MeetFigures OUTFITS.Coach.top): the parts in it are the shirt.
local GYM_COACH_TOP = Color3.fromRGB(28, 40, 78)
local TAG_WIDTH = 150
-- (the server builds the coaches' own bodies as it starts: they reach a player about 27 s into a new server)
local FIGURES_WAIT_SECONDS = 120

local started = false
-- The platform coach being stood in for -> the copy shown in his place (MeetChalkShot reads it).
local doubles: { [Model]: Model } = {}
-- Copies whose slaps land hard (Squatavious's jump slap): MeetChalkShot plays the louder slap and a bigger puff.
local hardSlappers: { [Model]: boolean } = {}
-- The gym owner's back slap (below): how far round off the lifter's back he stands.
local SLAP_ANGLE = math.rad(50)
-- He leads with the shoulder of the arm that reaches (turned this far), and leaves SLAP_GAP studs between his body and
-- theirs (user 2026-12-20: "coach is too close"; he stood square on, his belly at their back).
local SLAP_TURN = math.rad(55)
-- Copies that chalk the lifter's back from diagonally behind (the gym owner: his back slap below).
local asiders: { [Model]: boolean } = {}

--[[
	COACH SQUATAVIOUS'S JUMP SLAP (user 2026-11-24: "With squatavious Maby just have it where he jumps up in a funny way
	and slaps your back hard"). He is too short to reach the lifter's shoulders: in the coach's back-chalking loop
	(LocalMeetConfig.Chalk.CoachBackAnimationId) his hands came 1.35 studs under where the slaps land and 0.33 further
	back (measured in Studio 2026-11-24 against the lifter's UpperTorso at SlapAt 4.85 / 5.15). So round the two slaps he
	crouches, springs up and HANGS in the air through both slaps, knees tucked up like a cannonball, then lands with a
	squash: his open hands land where the gym coach's do, on the shoulders. Times in seconds of that loop; heights and
	moves in studs; angles in degrees.
]]
local JUMP = {
	crouch = 4.25, launch = 4.55, top = 4.75, fall = 5.25, land = 5.45, settle = 5.8,
	height = 1.35, forward = 0.33, float = 0.06,
	-- On the floor (the crouch and the landing squash) his hips drop exactly as far as his bent legs shorten, so the
	-- feet stay flat on the floor: thigh 0.52 + shin 0.42 (build_coach_bodies_01 SKELETONS), knee bent twice the hip,
	-- the shin then leans back the hip's angle: the drop is legLength * (1 - cos(hip)); 0.22 fully bent (hip 40 / knee
	-- 80). (A fixed drop sank his feet up to 0.27 into the floor, Studio 2026-11-24.)
	legLength = 0.94,
	tuckHip = 70, tuckKnee = 110, bendHip = 40, bendKnee = 80,
}
local JUMP_ANIMATION_ID = LocalMeetConfig.Chalk.CoachBackAnimationId

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Where the jump has him at loop time t: (up, forward, tuck 0..1 legs pulled up, bend 0..1 knees bent on the floor).
local function jumpAt(t: number): (number, number, number, number)
	local j = JUMP
	if t < j.crouch or t > j.settle then
		return 0, 0, 0, 0
	end
	local function drop(b: number): number
		return j.legLength * (1 - math.cos(math.rad(j.bendHip * b)))
	end
	local up, bend = 0, 0
	if t < j.launch then
		bend = smooth((t - j.crouch) / (j.launch - j.crouch))
		up = -drop(bend)
	elseif t < j.top then
		local u = (t - j.launch) / (j.top - j.launch)
		bend = 1 - smooth(u * 2)
		up = -drop(bend) + j.height * (1 - (1 - u) ^ 2)                           -- legs straighten, fast off the floor
	elseif t < j.fall then
		up = j.height + j.float * math.sin(math.pi * (t - j.top) / (j.fall - j.top))  -- the cartoon hang
	elseif t < j.land then
		local u = (t - j.fall) / (j.land - j.fall)
		up = j.height * (1 - u * u)                                                  -- dropping, faster and faster
	else
		-- touching down on the floor, then the squash: knees bend as the hips drop, and back up (landing already low
		-- with straight legs put his feet 0.12 into the floor, Studio 2026-11-24)
		local u = (t - j.land) / (j.settle - j.land)
		bend = math.sin(math.pi * math.clamp(u, 0, 1))
		up = -drop(bend)
	end
	local forward = j.forward * smooth((t - j.launch) / (j.top - j.launch)) * (1 - smooth((t - j.fall) / (j.land - j.fall)))
	local tuck = smooth((t - j.launch) / (j.top + 0.05 - j.launch)) * (1 - smooth((t - j.fall) / (j.land - j.fall)))
	return up, forward, tuck, bend
end

-- The back-chalking loop's time on the platform coach, or nil while he isn't playing it.
local function backLoopTime(animator: Animator?): number?
	if animator == nil then
		return nil
	end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local animation = track.Animation
		if animation and animation.AnimationId == JUMP_ANIMATION_ID then
			return track.TimePosition
		end
	end
	return nil
end

local function close(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.03
end

-- What the coach is called on the tag: "SQUATAVIOUS", "BENCHAMIN", "SUMO"; the gym owner's title for him.
local function tagFor(active: string): string
	local coach = QuestConfig.Coaches[active]
	if coach then
		return string.upper((string.gsub(coach.name, "^Coach%s+", "")))
	end
	return CoachingConfig.Owner.title
end

-- The figure shown on this screen for `figure` (its copy while one stands in for it), for effects placed on the body.
-- Copies placed again RIGHT NOW (a caller that just moved the platform coach this frame: MeetEndScene's walk to the
-- podium keeps him beside the lifter, and the copy would otherwise trail a frame behind, off the lifter's back).
local syncers: { [Model]: () -> () } = {}
function MeetCoachLook.syncNow(figure: Model?)
	local sync = figure and syncers[figure]
	if sync then
		sync()
	end
end

function MeetCoachLook.shownAs(figure: Model?): Model?
	if figure == nil then
		return nil
	end
	return doubles[figure] or figure
end

-- The copy of your coach standing within `radius` studs of `position` on this screen, if one is (the walk out's camera
-- keeps out of him: MeetLiftMoment).
function MeetCoachLook.shownNear(position: Vector3, radius: number): Model?
	for _, copy in pairs(doubles) do
		local root = copy.Parent and copy:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= radius then
			return copy
		end
	end
	return nil
end

--[[
	How much bigger than the meet shots were made for the coach shown for `figure` is (1 = fits them as they are; user
	2026-12-18: "i want the camera to change depending on the coach size its just gym owner that is too big to fit in
	frame"). Measured by his upper torso's size against SHOT_TORSO, the biggest torso the shots fit (Benchamin's, 4.3):
	Squatavious, Benchamin and Sumo give 1, the gym owner's own body (3.4 x 4.4 x 3.0) about 1.4. The ritual and chalk
	shots move back by this.
]]
local SHOT_TORSO = 4.4
function MeetCoachLook.sizeFactor(figure: Model?): number
	local shown = MeetCoachLook.shownAs(figure)
	local torso = shown and shown:FindFirstChild("UpperTorso")
	if torso == nil or not torso:IsA("BasePart") then
		return 1
	end
	return math.max(1, torso.Size.Magnitude / SHOT_TORSO)
end

-- The way from the lifter to the choosing shot's camera (nil: no such shot): which side of them he chalks their back from.
local shotWay: Vector3? = nil
function MeetCoachLook.setShotWay(way: Vector3?)
	shotWay = way
end

-- Where the coach shown for `figure` will stand to chalk the back of a lifter at `at` facing `ahead`, on the side `side`
-- (1 their right, -1 their left): MeetChalkShot frames him there before he arrives.
local ASIDE_STUDS = 3.7
function MeetCoachLook.backPlace(figure: Model?, at: Vector3, ahead: Vector3, side: number): CFrame
	local shown = figure and doubles[figure]
	local across = ahead:Cross(Vector3.yAxis)
	if shown and asiders[shown] then
		local away = -ahead * math.cos(SLAP_ANGLE) + across * side * math.sin(SLAP_ANGLE)
		return CFrame.lookAt(at + away * ASIDE_STUDS, at) * CFrame.Angles(0, -side * SLAP_TURN, 0)
	end
	return CFrame.lookAt(at - ahead * LocalMeetConfig.Chalk.CoachBehindStuds, at)
end

-- Whether the coach shown for `figure` slaps hard (Squatavious's jump slap: the louder slap, the bigger puff).
function MeetCoachLook.slapsHard(figure: Model?): boolean
	local shown = figure and doubles[figure]
	return shown ~= nil and hardSlappers[shown] == true
end

-- The copy's body stays this far clear of the lifter in front of him (studs), whoever is within LIFTER_SIDE_REACH of his
-- line forward.
local BODY_GAP = 0.3
local LIFTER_SIDE_REACH = 2.2

-- A body's front-to-back depth: its torso pieces (chest and belly), never its whole box (fitted clothes report a far-off
-- place, and reaching arms are not body).
local function depthOf(model: Model?): number
	local deepest = 0
	for _, name in ipairs({ "UpperTorso", "LowerTorso" }) do
		local piece = model and model:FindFirstChild(name)
		if piece and piece:IsA("BasePart") then
			deepest = math.max(deepest, piece.Size.Z)
		end
	end
	return if deepest > 0 then deepest else 1
end

-- How long the platform's plain coach stays out of sight while this player's own is still loading (seconds).
local PLAIN_HIDDEN_SECONDS = 6

-- Hides (or shows again) every part of the platform's coach on this screen only.
local function hideHere(figure: Model, hidden: boolean): RBXScriptConnection?
	local function apply(d: Instance)
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
	for _, d in ipairs(figure:GetDescendants()) do
		apply(d)
	end
	-- (hand shapes, clothes and the clipboard can be added later)
	return if hidden then figure.DescendantAdded:Connect(apply) else nil
end

-- An animated joint: the bodies' rigs use AnimationConstraints (Studio 2026-11-24: the swapped bodies have no
-- Motor6Ds), older rigs Motor6Ds; both have a Transform the animations set.
local function isJoint(d: Instance): boolean
	return d:IsA("AnimationConstraint") or d:IsA("Motor6D")
end

-- The joint pairs: each of the copy's joints with the platform coach's joint of the same name in the same part.
local function jointPairs(copy: Model, figure: Model): { { any } }
	local pairsOut = {}
	for _, joint in ipairs(copy:GetDescendants()) do
		if isJoint(joint) and joint.Parent then
			local part = figure:FindFirstChild(joint.Parent.Name)
			local theirs = part and part:FindFirstChild(joint.Name)
			if theirs and isJoint(theirs) then
				table.insert(pairsOut, { joint, theirs })
			end
		end
	end
	return pairsOut
end

-- The clipboard parts of a figure, in a stable order (both figures' clipboards are the same model).
local function clipboardParts(figure: Model): { BasePart }
	local out = {}
	for _, child in ipairs(figure:GetChildren()) do
		if string.sub(child.Name, 1, 9) == "Clipboard" then
			local all: { Instance } = child:GetDescendants()
			table.insert(all, child)
			for _, d in ipairs(all) do
				if d:IsA("BasePart") then
					table.insert(out, d)
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	return out
end

--[[
	THE GYM OWNER'S BACK SLAP, MADE TO LAND (user 2026-12-20, a picture of the chalking: "the gym owner is not even like
	touching the lifter or making a make believe back slap, also the hands go from behind the coach all the way through
	the coach to then in front the coach, again has to be realistic no reason why and arms should be going inside each
	other"). His big round body can't stand right behind the lifter the way the gym coach's loop was made for: kept clear
	of their back, his hands stopped short in the air, and the loop's arm swing passed through his own belly. So while
	the back loop plays, his copy:
	  * stands DIAGONALLY behind the lifter (SLAP_ANGLE off their back, on the camera's side), facing their
	    upper back, just close enough that his near hand reaches it (SLAP_REACH of his arm) and never nearer than his
	    belly allows;
	  * puts his NEAR hand on their upper back, palm flat on it, by a two-joint arm solve (shoulder and elbow bent to land
	    the hand on the spot, the elbow down and out): rubbing the chalk in round the loop's rub times, pulled back
	    SLAP_WIND studs before each of the two slaps and landing flat on the slap times (LocalMeetConfig.Chalk.SlapAt);
	  * lets his FAR arm hang at his side, outside his body;
	  * eases into all of it and back out (SLAP_EASE per second), so nothing jumps.
	Display only, this screen only.
]]
local SLAP_REACH = 0.97
local SLAP_GAP = 1
local SLAP_WIND = 0.75
local SLAP_WIND_SECONDS = 0.22
local SLAP_EASE = 4
local SLAP_RUB_RADIUS = 0.14
local SLAP_RUB_SECONDS = 0.6

type ArmChain = { shoulder: any, elbow: any, wrist: any, upper: BasePart, hand: BasePart, sign: number }

local function jointIn(part: Instance?, name: string): any
	local joint = part and part:FindFirstChild(name)
	return if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then joint else nil
end

-- A joint's two frames: in its parent part's space, in its child part's space (nil when it isn't set up that way).
local function jointFrames(joint: any): (CFrame?, CFrame?)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	local a0, a1 = joint.Attachment0, joint.Attachment1
	if a0 == nil or a1 == nil then
		return nil, nil
	end
	return a0.CFrame, a1.CFrame
end

local function armChainOf(model: Model, side: string, sign: number): ArmChain?
	local upper, lower, hand = model:FindFirstChild(side .. "UpperArm"), model:FindFirstChild(side .. "LowerArm"),
		model:FindFirstChild(side .. "Hand")
	local shoulder, elbow, wrist = jointIn(upper, side .. "Shoulder"), jointIn(lower, side .. "Elbow"), jointIn(hand, side .. "Wrist")
	if shoulder == nil or elbow == nil or wrist == nil or upper == nil or hand == nil or not upper:IsA("BasePart")
		or not hand:IsA("BasePart") then
		return nil
	end
	for _, joint in ipairs({ shoulder, elbow, wrist }) do
		local c0, c1 = jointFrames(joint)
		if c0 == nil or c1 == nil then
			return nil
		end
		-- (the parent end must be the torso / upper arm / lower arm side)
		if joint:IsA("AnimationConstraint") and (joint.Attachment1.Parent ~= joint.Parent) then
			return nil
		end
	end
	return { shoulder = shoulder, elbow = elbow, wrist = wrist, upper = upper, hand = hand, sign = sign }
end

-- The child part's frame for `joint` turned by `transform`, from its parent part's frame.
local function childFrame(joint: any, parentFrame: CFrame, transform: CFrame): CFrame
	local c0, c1 = jointFrames(joint)
	return parentFrame * (c0 :: CFrame) * transform * (c1 :: CFrame):Inverse()
end

-- The joint turn that points `bone` (in the child part's space, from the joint) along `direction` in the world.
local function aimJoint(joint: any, parentFrame: CFrame, bone: Vector3, direction: Vector3): CFrame
	local c0, c1 = jointFrames(joint)
	local frame = parentFrame * (c0 :: CFrame)
	local from = (c1 :: CFrame):VectorToObjectSpace(bone)
	local to = frame:VectorToObjectSpace(direction)
	if from.Magnitude < 1e-4 or to.Magnitude < 1e-4 then
		return CFrame.identity
	end
	from, to = from.Unit, to.Unit
	local axis = from:Cross(to)
	local dot = math.clamp(from:Dot(to), -1, 1)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
end

-- Shoulder, elbow and wrist turns that put the hand's middle on `target` (the elbow bent toward `pole`) with the palm
-- facing `palmFacing`; also how far short the hand stays (studs, 0 when it reaches).
local function solveArm(chain: ArmChain, torsoFrame: CFrame, target: Vector3, pole: Vector3, palmFacing: Vector3)
	: (CFrame, CFrame, CFrame, number)
	local s0, s1 = jointFrames(chain.shoulder)
	local e0, e1 = jointFrames(chain.elbow)
	local w0, w1 = jointFrames(chain.wrist)
	local shoulderAt = (torsoFrame * (s0 :: CFrame)).Position
	local upperBone = (e0 :: CFrame).Position - (s1 :: CFrame).Position
	local lowerBone = ((w0 :: CFrame) * (w1 :: CFrame):Inverse()).Position - (e1 :: CFrame).Position
	local l1, l2 = upperBone.Magnitude, lowerBone.Magnitude
	local toTarget = target - shoulderAt
	local want = toTarget.Magnitude
	local d = math.clamp(want, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.02)
	local dir = if want > 1e-3 then toTarget.Unit else Vector3.new(0, -1, 0)
	local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
	local h = math.sqrt(math.max(0, l1 * l1 - a * a))
	local bend = pole - dir * pole:Dot(dir)
	bend = if bend.Magnitude > 1e-3 then bend.Unit else dir:Cross(Vector3.yAxis).Unit
	local elbowAt = shoulderAt + dir * a + bend * h
	local shoulderTurn = aimJoint(chain.shoulder, torsoFrame, upperBone, elbowAt - shoulderAt)
	local upperFrame = childFrame(chain.shoulder, torsoFrame, shoulderTurn)
	local handAt = shoulderAt + dir * d
	local elbowTurn = aimJoint(chain.elbow, upperFrame, lowerBone, handAt - (upperFrame * (e0 :: CFrame)).Position)
	local lowerFrame = childFrame(chain.elbow, upperFrame, elbowTurn)
	-- the palm: turned about the forearm's line until it faces `palmFacing` (a right palm faces -X, a left one +X)
	local wristFrame = lowerFrame * (w0 :: CFrame)
	local handRest = wristFrame * (w1 :: CFrame):Inverse()
	local along = handRest.Position - wristFrame.Position
	local wristTurn = CFrame.identity
	if along.Magnitude > 1e-3 then
		along = along.Unit
		local palm = handRest:VectorToWorldSpace(Vector3.new(-chain.sign, 0, 0))
		local p = palm - along * palm:Dot(along)
		local f = palmFacing - along * palmFacing:Dot(along)
		if p.Magnitude > 1e-3 and f.Magnitude > 1e-3 then
			p, f = p.Unit, f.Unit
			local angle = math.atan2(along:Dot(p:Cross(f)), p:Dot(f))
			wristTurn = CFrame.fromAxisAngle(wristFrame:VectorToObjectSpace(along), angle)
		end
	end
	return shoulderTurn, elbowTurn, wristTurn, math.max(0, want - d)
end

-- How far the hand is pulled back off the back (studs) at loop time `t`: up before each slap, flat on it at the slap.
local function slapWind(t: number): number
	local out = 0
	for _, at in ipairs(LocalMeetConfig.Chalk.SlapAt) do
		local x = t - at
		if x > -SLAP_WIND_SECONDS and x < 0 then
			out += SLAP_WIND * math.sin(math.pi * (x + SLAP_WIND_SECONDS) / SLAP_WIND_SECONDS)
		end
	end
	return out
end

-- The small circle the hand rubs on the back round each of the loop's rub times: (across, up) in studs.
local function slapRub(t: number): (number, number)
	local across, up = 0, 0
	for _, at in ipairs(LocalMeetConfig.Chalk.RubAt) do
		local x = t - at
		if math.abs(x) < SLAP_RUB_SECONDS then
			local amount = SLAP_RUB_RADIUS * (1 - math.abs(x) / SLAP_RUB_SECONDS)
			local turn = x / SLAP_RUB_SECONDS * 4 * math.pi
			across += math.cos(turn) * amount
			up += math.sin(turn) * amount
		end
	end
	return across, up
end

--[[
	Stands a copy of `template` (a lift coach's dressed figure) in for `figure` on this screen until `billboard` (the
	coach's tag in this player's screen) goes away. Returns whether it did.
]]
local function standIn(figure: Model, template: Model, billboard: BillboardGui, jumps: boolean, sideSlap: boolean?): boolean
	local theirRoot = figure:FindFirstChild("HumanoidRootPart")
	local theirHumanoid = figure:FindFirstChildOfClass("Humanoid")
	if theirRoot == nil or not theirRoot:IsA("BasePart") or theirHumanoid == nil or doubles[figure] then
		return false
	end
	local copy = template:Clone()
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		copy:Destroy()
		return false
	end
	root.Anchored = true
	-- (it only follows: no state machine, no animator of its own)
	humanoid.EvaluateStateMachine = false
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		animator:Destroy()
	end
	copy.Name = "YourCoach"
	-- (user 2026-12-11, live game: the coach "not talking with their body") A muscle body's own hand piece is a fist;
	-- its open hand is the "Open" shape (HandShapeAnimator shows it on a body with an animator, and this copy has none),
	-- so the talking coach's hands stayed clenched. The copy shows its open hands for good.
	local shapes = copy:FindFirstChild("HandShapes") -- (HandShapeConfig.FolderName)
	if shapes then
		for _, side in ipairs({ "Left", "Right" }) do
			local open, hand = shapes:FindFirstChild("Open_" .. side), copy:FindFirstChild(side .. "Hand")
			if open and open:IsA("BasePart") and hand and hand:IsA("BasePart") then
				hand.Transparency = 1
				open.Transparency = 0
			end
		end
	end
	local joints = jointPairs(copy, figure)
	local mine, theirs = clipboardParts(copy), clipboardParts(figure)
	-- THE GYM OWNER'S BACK SLAP (see above): his arms, his torso's joints, and how far into it he is (0..1).
	local arms: { ArmChain } = {}
	local rootJoint = jointIn(copy:FindFirstChild("LowerTorso"), "Root")
	local waistJoint = jointIn(copy:FindFirstChild("UpperTorso"), "Waist")
	if sideSlap and rootJoint and waistJoint then
		local right, left = armChainOf(copy, "Right", 1), armChainOf(copy, "Left", -1)
		if right and left then
			arms = { right, left }
		end
	end
	local slapIn = 0
	local slapSide: number? = nil
	-- His spot for this back loop: worked out as it starts and kept, his feet planted while only his arm follows the
	-- lifter (worked out each frame, he slid about the floor as they bent over the bowl, Studio 2026-12-20).
	local slapStand: CFrame? = nil
	if #arms == 2 then
		asiders[copy] = true
	end
	-- A short coach stands lower, a long-legged one higher: each on his own legs, the same floor.
	local lift = humanoid.HipHeight - theirHumanoid.HipHeight
	local hideConnection = hideHere(figure, true)
	-- Squatavious's legs, for the jump's tuck (the joints in his thigh and shin parts).
	local legJoints: { [any]: string } = {}
	if jumps then
		for _, pair in ipairs(joints) do
			local name = pair[1].Name
			if name == "LeftHip" or name == "RightHip" then
				legJoints[pair[1]] = "hip"
			elseif name == "LeftKnee" or name == "RightKnee" then
				legJoints[pair[1]] = "knee"
			elseif name == "LeftAnkle" or name == "RightAnkle" then
				legJoints[pair[1]] = "ankle"
			end
		end
		hardSlappers[copy] = true
	end

	-- THE REACH (the back chalking and slaps, where the coach's hands land ON the lifter): a coach whose arms reach
	-- further or shorter than the gym coach's would rub and slap inside the lifter's back or in the air (Coach Sumo's
	-- long arms: his slaps 0.36 into the lifter's back, Studio 2026-11-24). While that loop plays, the copy stands as far
	-- forward or back as keeps his hands where the gym coach's are (forward of his own feet, both hands' average, from
	-- the last frame), eased so it never jumps. Squatavious's jump does it his way (JUMP.forward).
	local theirHands = { figure:FindFirstChild("RightHand"), figure:FindFirstChild("LeftHand") }
	local myHands = { copy:FindFirstChild("RightHand"), copy:FindFirstChild("LeftHand") }
	local myUpperArms = { copy:FindFirstChild("RightUpperArm"), copy:FindFirstChild("LeftUpperArm") }
	local reach = 0
	-- ...and as WIDE: each shoulder turns a little out or in (about the torso's up axis) so each hand keeps the gym
	-- coach's hand's sideways place (Sumo's long forearms crossed his hands over the middle of the lifter's back, the two
	-- hands through each other, Studio 2026-11-24). Radians, right then left; at most SPREAD_LIMIT.
	local spread = { 0, 0 }
	local SPREAD_LIMIT = 0.6
	-- ...and as HIGH: each shoulder tips down or up (about the torso's sideways axis) so each hand keeps the gym coach's
	-- hand's height, and never above the lifter's upper back (user 2026-11-27, State: Coach Benchamin's
	-- hand came up by the lifter's head. Measured in Studio: the gym coach's own chalking puts his hands 1.1 to 1.5 studs
	-- over a Skinny lifter's UpperTorso middle, 0.8 from the head, so the cap does the work). Radians, right then left; at
	-- most PITCH_LIMIT.
	local pitch = { 0, 0 }
	local PITCH_LIMIT = 0.9
	-- Studs under the bottom of the lifter's Head: the upper back, under the shoulder line. (Measured from the head, not the
	-- UpperTorso part: on the lifter bodies that part reaches above the head's bottom, so 0.15 and 0.5 under it still had
	-- the hands at the neck, Studio 2026-11-27; big head accessories hang down to the shoulders too.)
	local UNDER_HEAD = 0.6
	local shoulderSide: { [any]: number } = {}
	for _, pair in ipairs(joints) do
		if pair[1].Name == "RightShoulder" then
			shoulderSide[pair[1]] = 1
		elseif pair[1].Name == "LeftShoulder" then
			shoulderSide[pair[1]] = 2
		end
	end

	local function spreadStep(base: CFrame, rate: number, backTop: number?)
		for i = 1, 2 do
			local theirs, mine, upper = theirHands[i], myHands[i], myUpperArms[i]
			if theirs and mine and upper and theirs:IsA("BasePart") and mine:IsA("BasePart") and upper:IsA("BasePart") then
				local g = base:PointToObjectSpace(theirs.Position)
				local mineRoot = (root :: BasePart).CFrame
				local c = mineRoot:PointToObjectSpace(mine.Position)
				local s = mineRoot:PointToObjectSpace(upper.Position)
				-- (a turn about the up axis moves a hand out in front sideways by about its distance in front times the turn)
				local inFront = math.max(0.3, s.Z - c.Z)
				local turn = -(g.X - c.X) / inFront
				spread[i] = math.clamp(spread[i] + turn * rate, -SPREAD_LIMIT, SPREAD_LIMIT)
				-- (a turn about the sideways axis lifts a hand out in front by about its distance in front times the turn)
				-- (heights in the world: the copy stands on its own, longer or shorter, legs)
				local wantY = theirs.Position.Y
				if backTop then
					wantY = math.min(wantY, backTop)
				end
				local tip = (wantY - mine.Position.Y) / inFront
				pitch[i] = math.clamp(pitch[i] + tip * rate, -PITCH_LIMIT, PITCH_LIMIT)
			end
		end
	end

	local function reachTarget(base: CFrame): number
		local sum, n = 0, 0
		for i = 1, 2 do
			local theirs, mine = theirHands[i], myHands[i]
			if theirs and mine and theirs:IsA("BasePart") and mine:IsA("BasePart") then
				-- (root space: -Z is forward; the copy's own root, without this frame's move)
				local g = base:PointToObjectSpace(theirs.Position)
				local c = (root :: BasePart).CFrame:PointToObjectSpace(mine.Position)
				sum += c.Z - g.Z
				n += 1
			end
		end
		return if n > 0 then sum / n else 0
	end

	-- A jump once begun runs on its own clock to the landing (os.clock when it was at JUMP.crouch). It used to follow
	-- the back loop's time, so a lifter walking out mid-jump stopped the loop and froze him half way (user 2026-11-24:
	-- "he does not fully complete the jump ... then just stops because I'm already walking out").
	local jumpClock: number? = nil

	local function follow(dt: number)
		local up, forward, tuck, bend = 0, 0, 0, 0
		local t = backLoopTime(theirHumanoid:FindFirstChildOfClass("Animator"))
		local base = (theirRoot :: BasePart).CFrame
		if jumps then
			local now = os.clock()
			if jumpClock and now - jumpClock > JUMP.settle - JUMP.crouch then
				jumpClock = nil
			end
			if jumpClock == nil and t and t >= JUMP.crouch and t < JUMP.settle then
				jumpClock = now - (t - JUMP.crouch)
			end
			if jumpClock then
				up, forward, tuck, bend = jumpAt(JUMP.crouch + (now - jumpClock))
			end
		else
			local rate = math.min(1, (dt or 0) * 10)
			local target = if t then reachTarget(base) else 0
			reach += (target - reach) * rate
			forward = reach
			if t then
				-- (the lifter whose back he chalks: this player, his coach)
				local character = Players.LocalPlayer.Character
				local head = character and character:FindFirstChild("Head")
				local backTop = if head and head:IsA("BasePart")
					then head.Position.Y - head.Size.Y / 2 - UNDER_HEAD
					else nil
				spreadStep(base, rate, backTop)
			else
				spread[1] -= spread[1] * rate
				spread[2] -= spread[2] * rate
				pitch[1] -= pitch[1] * rate
				pitch[2] -= pitch[2] * rate
			end
		end
		local ahead = Vector3.new(base.LookVector.X, 0, base.LookVector.Z)
		ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zero
		-- NEVER INTO THE LIFTER (user 2026-12-19, a picture of Benchamin chalking their back: "hes inside my character"):
		-- the reach above moved a short-armed, big-bodied copy forward until his hands met the gym coach's, and his chest
		-- went through the lifter's back. Whatever the reach, his body stays BODY_GAP clear of the lifter in front of him
		-- (their torsos' depths; his hands may then fall a little short of the back).
		local character = Players.LocalPlayer.Character
		local lifterRoot = character and character:FindFirstChild("HumanoidRootPart")
		if lifterRoot and lifterRoot:IsA("BasePart") then
			local offset = lifterRoot.Position - base.Position
			local along = offset:Dot(ahead)
			local across = (offset - ahead * along)
			across = Vector3.new(across.X, 0, across.Z)
			if along > 0 and across.Magnitude < LIFTER_SIDE_REACH then
				-- (and a step back when even his own spot is too near)
				local need = depthOf(copy) / 2 + depthOf(character) / 2 + BODY_GAP
				forward = math.min(forward, along - need)
			end
		end
		root.CFrame = base + Vector3.new(0, lift + up, 0) + ahead * forward
		for _, pair in ipairs(joints) do
			local leg = legJoints[pair[1]]
			if leg and (tuck > 0 or bend > 0) then
				-- (hips swing the thighs forward, knees fold the shins back: the cannonball tuck in the air, a knee bend on
				-- the floor for the crouch and the landing; on the floor the ankles tip the feet back flat, else the bent
				-- shin tipped them toes-down into the floor, Studio 2026-11-24; in the air the toes stay pointed)
				local degrees = if leg == "hip" then JUMP.tuckHip * tuck + JUMP.bendHip * bend
					elseif leg == "knee" then -(JUMP.tuckKnee * tuck + JUMP.bendKnee * bend)
					else (JUMP.bendKnee - JUMP.bendHip) * bend
				pair[1].Transform = pair[2].Transform * CFrame.Angles(math.rad(degrees), 0, 0)
			elseif shoulderSide[pair[1]] and (spread[shoulderSide[pair[1]]] ~= 0 or pitch[shoulderSide[pair[1]]] ~= 0) then
				-- (the turns in the torso's frame, before the animation's own shoulder turn)
				local i = shoulderSide[pair[1]]
				pair[1].Transform = CFrame.Angles(pitch[i], spread[i], 0) * pair[2].Transform
			else
				pair[1].Transform = pair[2].Transform
			end
		end
		if #arms == 2 then
			local character = Players.LocalPlayer.Character
			local lifterTorso = character and character:FindFirstChild("UpperTorso")
			local lifterRoot = character and character:FindFirstChild("HumanoidRootPart")
			local ready = t ~= nil and lifterTorso ~= nil and lifterTorso:IsA("BasePart") and lifterRoot ~= nil
				and lifterRoot:IsA("BasePart")
			slapIn += ((if ready then 1 else 0) - slapIn) * math.min(1, (dt or 0) * SLAP_EASE)
			if not ready and slapIn < 0.01 then
				slapSide, slapStand = nil, nil
			end
			if slapIn > 0.002 and lifterTorso and lifterTorso:IsA("BasePart") and lifterRoot and lifterRoot:IsA("BasePart") then
				local loopTime = t or LocalMeetConfig.Chalk.SlapAt[2] + 1
				local look = lifterRoot.CFrame.LookVector
				local ahead = Vector3.new(look.X, 0, look.Z)
				ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.new(0, 0, -1)
				local across = ahead:Cross(Vector3.yAxis)
				if slapSide == nil then
					-- (behind them on the camera's side: the camera looks at the lifter from in front, so he is behind them and
					-- his hand on their back shows over their shoulder; on the far side it was hidden by their body. The
					-- choosing shot says which side it takes: the camera itself is still on its way there as a round opens, and
					-- he took the far side from it, Studio 2026-12-20)
					local camera = Workspace.CurrentCamera
					local way = shotWay or (camera.CFrame.Position - lifterRoot.Position)
					slapSide = if way:Dot(across) > 0 then 1 else -1
				end
				local side = slapSide :: number
				local size = lifterTorso.Size
				-- the spot his hand works on: the top of their shoulder on his side, toward the back (the trap: rule 9 of the
				-- animation gate, "the coach SLAPS the lifter's shoulders, traps and neck"; on the upper back it was hidden
				-- behind their body from the shot in front of them), just under their head's bottom; its surface faces up
				-- and back
				local lifterHead = character and character:FindFirstChild("Head")
				local trapY = if lifterHead and lifterHead:IsA("BasePart") then lifterHead.Position.Y - lifterHead.Size.Y / 2 - 0.25
					else lifterTorso.Position.Y + size.Y * 0.4
				local spot = lifterTorso.CFrame:PointToWorldSpace(Vector3.new(side * size.X * 0.3, 0, size.Z * 0.2))
				spot = Vector3.new(spot.X, trapY, spot.Z)
				local backOut = (Vector3.new(0, 0.8, 0) - lifterTorso.CFrame.LookVector * 0.6).Unit
				-- where he stands: diagonally behind, his near shoulder SLAP_REACH of his arm from the spot as they stand up
				-- straight (over their root, not where the bend has it now)
				local away = (-ahead * math.cos(SLAP_ANGLE) + across * side * math.sin(SLAP_ANGLE)).Unit
				local near = if side > 0 then arms[2] else arms[1]
				local far = if side > 0 then arms[1] else arms[2]
				local s0 = jointFrames(near.shoulder)
				local e0 = jointFrames(near.elbow)
				local w0, w1 = jointFrames(near.wrist)
				local armLength = ((e0 :: CFrame).Position - (select(2, jointFrames(near.shoulder)) :: CFrame).Position).Magnitude
					+ (((w0 :: CFrame) * (w1 :: CFrame):Inverse()).Position - (select(2, jointFrames(near.elbow)) :: CFrame).Position).Magnitude
				-- (his shoulder's place on his body, from his root, standing: sideways, up, forward)
				local restTorso = childFrame(waistJoint, childFrame(rootJoint, CFrame.identity, CFrame.identity), CFrame.identity)
				local shoulderRest = (restTorso * (s0 :: CFrame)).Position
				local floorY = (base.Position + Vector3.new(0, lift, 0)).Y
				local rise = spot.Y - (floorY + shoulderRest.Y)
				local reach = SLAP_REACH * armLength
				-- (that shoulder's place once he is turned: out to the side, and forward; -Z is forward)
				local out = math.abs(shoulderRest.X)
				local sideways = out * math.cos(SLAP_TURN) + shoulderRest.Z * math.sin(SLAP_TURN)
				local forwards = out * math.sin(SLAP_TURN) - shoulderRest.Z * math.cos(SLAP_TURN)
				local distance = math.sqrt(math.max(0, reach * reach - sideways * sideways - rise * rise)) + forwards
				local lifterFlat = Vector3.new(lifterRoot.Position.X, floorY, lifterRoot.Position.Z)
				local spotFlat = lifterFlat + across * side * size.X * 0.3 - ahead * size.Z * 0.2
				local at = spotFlat + away * distance
				-- never nearer than his body, theirs and the gap between allow
				local apart = depthOf(copy) / 2 + depthOf(character) / 2 + SLAP_GAP
				if (at - lifterFlat).Magnitude < apart then
					at = lifterFlat + (at - lifterFlat).Unit * apart
				end
				local stand = slapStand or CFrame.lookAt(at, spotFlat) * CFrame.Angles(0, near.sign * SLAP_TURN, 0)
				slapStand = stand
				root.CFrame = root.CFrame:Lerp(stand, slapIn)
				-- the arms, from where this frame puts his torso
				local lowerTorso = childFrame(rootJoint, root.CFrame, rootJoint.Transform)
				local torsoFrame = childFrame(waistJoint, lowerTorso, waistJoint.Transform)
				local rubAcross, rubUp = slapRub(loopTime)
				local handDepth = near.hand.Size.X / 2
				local target = spot + backOut * (handDepth + slapWind(loopTime)) + across * rubAcross
					- lifterTorso.CFrame.LookVector * rubUp
				local outward = root.CFrame.RightVector * near.sign
				local sT, eT, wT = solveArm(near, torsoFrame, target, Vector3.new(0, -1, 0) + outward * 0.7, -backOut)
				near.shoulder.Transform = near.shoulder.Transform:Lerp(sT, slapIn)
				near.elbow.Transform = near.elbow.Transform:Lerp(eT, slapIn)
				near.wrist.Transform = near.wrist.Transform:Lerp(wT, slapIn)
				-- the far arm hanging at his side, outside his body, palm in
				local fs0 = jointFrames(far.shoulder)
				local farShoulder = (torsoFrame * (fs0 :: CFrame)).Position
				local farOut = root.CFrame.RightVector * far.sign
				local hang = farShoulder + Vector3.new(0, -armLength * 0.92, 0) + farOut * 0.35 + root.CFrame.LookVector * 0.1
				local fsT, feT, fwT = solveArm(far, torsoFrame, hang, -root.CFrame.LookVector + farOut * 0.3, -farOut)
				far.shoulder.Transform = far.shoulder.Transform:Lerp(fsT, slapIn)
				far.elbow.Transform = far.elbow.Transform:Lerp(feT, slapIn)
				far.wrist.Transform = far.wrist.Transform:Lerp(fwT, slapIn)
			end
		end
		if #mine == #theirs then
			for i, part in ipairs(mine) do
				part.Transparency = theirs[i].Transparency
			end
		end
	end
	follow()
	copy.Parent = Workspace
	doubles[figure] = copy
	syncers[figure] = function()
		root.CFrame = (theirRoot :: BasePart).CFrame + Vector3.new(0, lift, 0)
	end
	-- the tag and the speech bubble over the copy's head
	local head = copy:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		billboard.Adornee = head
	end
	-- (after the animations have posed the real coach this frame, before it is drawn)
	local stepping = RunService.PreSimulation:Connect(follow)

	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		stepping:Disconnect()
		if hideConnection then
			hideConnection:Disconnect()
		end
		doubles[figure] = nil
		syncers[figure] = nil
		hardSlappers[copy] = nil
		asiders[copy] = nil
		copy:Destroy()
		-- (a scene's own coach, MeetEndScene, is about to be removed: he is not shown plain for his last moments)
		if figure.Parent and figure:GetAttribute("OnlyForUserId") == nil then
			hideHere(figure, false)
		end
	end
	billboard.AncestryChanged:Connect(function()
		if not billboard:IsDescendantOf(game) then
			finish()
		end
	end)
	figure.AncestryChanged:Connect(function()
		if not figure:IsDescendantOf(Workspace) then
			finish()
		end
	end)
	return true
end

--[[
	THE GYM OWNER'S OWN CHALKING (user 2026-11-27, after Coach Benchamin's hands were fixed: "Yes, fix it"): the free coach
	has no copy standing in for him, so his own figure's arms are tipped on this screen instead. While he chalks this
	player's back, each shoulder tips down just enough that its hand stays under the player's shoulder line (UNDER_HEAD
	under the Head's bottom: the gym coach's chalk move put his hands up by a Skinny lifter's head, 0.8 from its middle).
	The animation poses him afresh every frame and the tip is put on top, nudged a little each frame, so it never jumps. Display only, this screen only; other players see him as the animation has him.
]]
local OWNER_PITCH_LIMIT = 0.9 -- radians
local OWNER_UNDER_HEAD = 0.6 -- studs under the bottom of the lifter's Head

local function capOwnHands(figure: Model, billboard: BillboardGui)
	local theirRoot = figure:FindFirstChild("HumanoidRootPart")
	local theirHumanoid = figure:FindFirstChildOfClass("Humanoid")
	if theirRoot == nil or not theirRoot:IsA("BasePart") or theirHumanoid == nil then
		return
	end
	-- (his joints are AnimationConstraints, the newer kind; Motor6D too, for any older figure: both have Transform)
	local sides: { { shoulder: any, hand: BasePart, upper: BasePart } } = {}
	for _, names in ipairs({ { "RightShoulder", "RightHand", "RightUpperArm" }, { "LeftShoulder", "LeftHand", "LeftUpperArm" } }) do
		local upper = figure:FindFirstChild(names[3])
		local hand = figure:FindFirstChild(names[2])
		local shoulder = upper and upper:FindFirstChild(names[1])
		if shoulder and (shoulder:IsA("Motor6D") or shoulder:IsA("AnimationConstraint")) and hand and hand:IsA("BasePart")
			and upper and upper:IsA("BasePart") then
			table.insert(sides, { shoulder = shoulder, hand = hand, upper = upper })
		end
	end
	if #sides == 0 then
		return
	end
	local pitch = { 0, 0 }
	local stepping = RunService.PreSimulation:Connect(function(dt: number)
		local t = backLoopTime(theirHumanoid:FindFirstChildOfClass("Animator"))
		local character = Players.LocalPlayer.Character
		local head = character and character:FindFirstChild("Head")
		local backTop = if t and head and head:IsA("BasePart") then head.Position.Y - head.Size.Y / 2 - OWNER_UNDER_HEAD
			else nil
		local rate = math.min(1, (dt or 0) * 12)
		local rootFrame = (theirRoot :: BasePart).CFrame
		for i, side in ipairs(sides) do
			if backTop then
				-- (a turn about the sideways axis moves a hand out in front up or down by about its distance in front
				-- times the turn. The hand read here was posed last frame, tip and all, so the tip is nudged toward the
				-- line, never above the animation's own pose)
				local c = rootFrame:PointToObjectSpace(side.hand.Position)
				local s = rootFrame:PointToObjectSpace(side.upper.Position)
				local inFront = math.max(0.3, s.Z - c.Z)
				pitch[i] = math.clamp(pitch[i] + (backTop - side.hand.Position.Y) / inFront * rate, -OWNER_PITCH_LIMIT, 0)
			else
				pitch[i] -= pitch[i] * rate
			end
			if math.abs(pitch[i]) > 1e-3 then
				side.shoulder.Transform = CFrame.Angles(pitch[i], 0, 0) * side.shoulder.Transform
			end
		end
	end)
	local function finish()
		stepping:Disconnect()
	end
	billboard.AncestryChanged:Connect(function()
		if not billboard:IsDescendantOf(game) then
			finish()
		end
	end)
	figure.AncestryChanged:Connect(function()
		if not figure:IsDescendantOf(Workspace) then
			finish()
		end
	end)
end

function MeetCoachLook.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local remotes = CoachingRemotes.waitForClient(ReplicatedStorage)

	local function activeCoach(): string
		for _ = 1, 4 do
			local ok, view = pcall(function()
				return remotes.get:InvokeServer()
			end)
			if ok and typeof(view) == "table" and typeof(view.active) == "string" then
				return view.active
			end
			task.wait(0.5)
		end
		return CoachingConfig.OwnerId
	end

	-- The figure named `id`, whole, or nil when it doesn't come. (The folder reaches the player before what is in it: looked
	-- into the moment it appeared it was empty, and a meet joined early in a new server showed the platform's plain coach
	-- under the gym owner's name for the whole meet, Studio 2026-12-20.)
	-- (once whole he is whole for good: no waiting the next time)
	local settled: { [string]: Instance } = {}
	local function figureOf(id: string): Instance?
		local known = settled[id]
		if known and known.Parent then
			return known
		end
		local folder = ReplicatedStorage:WaitForChild(CoachingConfig.FiguresFolder, FIGURES_WAIT_SECONDS)
		local figure = folder and folder:WaitForChild(id, 15)
		if figure == nil then
			return nil
		end
		-- (his clothes go on a little after his body is made: without them for at most 12 s)
		figure:WaitForChild(ClothesConfig.FolderName, 12)
		-- (its parts come one by one too: until no more have come for half a second)
		local count = -1
		for _ = 1, 20 do
			local now = #figure:GetDescendants()
			if now == count and figure:FindFirstChild("HumanoidRootPart") then
				break
			end
			count = now
			task.wait(0.5)
		end
		if figure:FindFirstChild(ClothesConfig.FolderName) then
			settled[id] = figure
		end
		return figure
	end

	-- A coach's tag arrived on this screen: that platform's coach is this player's coach for this meet.
	local function dressNow(billboard: BillboardGui)
		local active = activeCoach()
		local label = billboard:FindFirstChild("Name")
		if label and label:IsA("TextLabel") then
			label.Text = tagFor(active)
			label.Size = UDim2.fromOffset(TAG_WIDTH, label.Size.Y.Offset)
		end
		local coach = QuestConfig.Coaches[active]
		local head = billboard.Adornee
		local figure = head and head.Parent
		if coach == nil and figure and figure:IsA("Model") then
			-- The gym owner: his own figure since 2026-12-01 (CoachingService builds it, named by his id); while it
			-- isn't there, the platform's coach as he is, his chalking hands kept under the shoulder line.
			local template = figureOf(CoachingConfig.OwnerId)
			if not billboard:IsDescendantOf(game) or not figure:IsDescendantOf(Workspace) then
				return -- the meet ended while waiting
			end
			if template and template:IsA("Model") and standIn(figure, template, billboard, false, true) then
				return
			end
			capOwnHands(figure, billboard)
			return
		end
		if coach == nil or figure == nil or not figure:IsA("Model") then
			return
		end
		-- His own body, standing in for the platform's coach.
		local template = figureOf(active)
		if not billboard:IsDescendantOf(game) or not figure:IsDescendantOf(Workspace) then
			return
		end
		if template and template:IsA("Model") and standIn(figure, template, billboard, active == "Squat") then
			return
		end
		-- (no figure to copy: the shirt in the coach's colour, on this screen only)
		for _, part in ipairs(figure:GetDescendants()) do
			if part:IsA("BasePart") and close(part.Color, GYM_COACH_TOP) then
				part.Color = coach.shirt
			end
		end
	end

	-- (the platform's plain coach is not seen while yours is on his way: at the end of a whole meet a stranger in a navy
	-- shirt had his arm round the winner for the scene's first moments, Studio 2026-12-23. At most PLAIN_HIDDEN_SECONDS:
	-- then better him than nobody.)
	local function outOfSight(figure: Model): () -> ()
		local adding = hideHere(figure, true)
		local shown = false
		local function showPlain()
			if shown then
				return
			end
			shown = true
			if adding then
				adding:Disconnect()
			end
			if doubles[figure] == nil and figure.Parent then
				hideHere(figure, false)
			end
		end
		task.delay(PLAIN_HIDDEN_SECONDS, showPlain)
		return showPlain
	end

	local function dress(billboard: BillboardGui)
		local head = billboard.Adornee
		local figure = head and head.Parent
		if figure == nil or not figure:IsA("Model") or doubles[figure] then
			dressNow(billboard)
			return
		end
		local showPlain = outOfSight(figure)
		dressNow(billboard)
		showPlain()
	end

	-- A scene's own coach (server MeetEndScene) reaches this screen a moment before his tag does: hidden from the start.
	local function hideScenes(item: Instance)
		if item:IsA("Model") and item:GetAttribute("OnlyForUserId") == player.UserId and doubles[item] == nil then
			outOfSight(item)
		end
	end
	for _, item in ipairs(CollectionService:GetTagged("PrivateFigure")) do
		hideScenes(item)
	end
	CollectionService:GetInstanceAddedSignal("PrivateFigure"):Connect(hideScenes)

	local function watch(child: Instance)
		if child:IsA("BillboardGui") and child.Name == "CoachTag" then
			task.spawn(dress, child)
		end
	end
	for _, child in ipairs(playerGui:GetChildren()) do
		watch(child)
	end
	playerGui.ChildAdded:Connect(watch)
end

return MeetCoachLook
