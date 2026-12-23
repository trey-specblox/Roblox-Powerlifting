--!strict
--[[
	SuitCutscene
	Client / Meet

	The coach's cutscene when a player wins a rare suit at a meet (GAME_DESIGN §35.12, user 2026-11-06), played out as a scene:

		the win comes, and all the screen's UI disappears at once
		YOUR coach (the one you chose, his own body and clothes) walks in carrying the suit in both hands
		he hands it over: the player's hands come up and take hold of it, the coach's let go, the big sound
		the two stay as they are, the coach looking at the player, and the coach's talk screen opens over the shot
		(CoachDialogue, the same one as in the gym):
			"You should use this..."
			"Let me see you try it on. I have to know if you can handle it."
		then the answers: "Let's do it." (GearRemotes.START_TEST: the server checks it and moves the player to the test) or
		"Not yet." (MY GEAR has the same button). The suit stays locked until the test is passed.

	REDONE 2026-12-23 (user, on the live game: the scene still had the old COACH screen and a plain stand-in body; and
	"smooth camera movement, no sharp camera turns or changes. Smooth camera movement for all cinematics"; "The user is
	never the center"). One camera move from start to end: it holds the player in the middle while the coach walks in,
	drifts a little closer for the handover, then eases across to leave the left of the screen to the talk screen.

	Hands really hold the suit: each hand is pulled by an IKControl onto a grip point on it (attachments on the suit), so the arms
	follow it whatever size the player's body is.

	Everything in the scene is a copy only this player sees: the coach, the suit, and the player held still. Display
	only: the suit is already saved when this starts. Whatever goes wrong, the player gets their screen and camera back.

	Also plays the big sound when a test is passed.

	PERFORMANCE: one coach figure (a second in the talk screen's portrait) and one suit (about 20 pieces, up to 10,000 triangles),
	four IK arms, for about 15 seconds, on the winner's screen only. All destroyed after.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local MuscleMoveAnimations = require(ConfigFolder:WaitForChild("MuscleMoveAnimations"))
local WornGearConfig = require(ConfigFolder:WaitForChild("WornGearConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local GearRemotes = require(EconomyFolder:WaitForChild("GearRemotes"))
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local ShopRemotes = require(EconomyFolder:WaitForChild("ShopRemotes"))
local ClothesConfig = require(ConfigFolder:WaitForChild("ClothesConfig"))
local CoachingConfig = require(ConfigFolder:WaitForChild("CoachingConfig"))
local QuestConfig = require(ConfigFolder:WaitForChild("QuestConfig"))
local CoachingRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("CoachingRemotes"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local CoachVoice = require(script.Parent:WaitForChild("CoachVoice"))
local CoachDialogue = require(UIFolder:WaitForChild("CoachDialogue"))
local MenuKeys = require(UIFolder:WaitForChild("MenuKeys"))

local SuitCutscene = {}

local CAMERA_NAME = "SuitCutsceneCamera"
local LINE_ONE = "You should use this..."
local LINE_TWO = "Let me see you try it on. I have to know if you can handle it."
-- The coach says both out loud (user 2026-12-23: "like a scout ... waiting for the user to get strong enough and now is the
-- time"): their keys in CoachVoiceConfig. A coach without the takes just types them.
local KEY_ONE, KEY_TWO = "X1", "X2"
local PAUSE_AFTER_LINE = 1.1
-- How long the player's own coach is waited for while his clothes are being made, and any coach at all.
local COACH_WAIT_SECONDS, COACH_WAIT_MAX = 12, 30
-- After the last word is spoken, before the answers show.
local PAUSE_BEFORE_ANSWERS = 0.25
-- How far off the coach starts and how far from the player they stop, in studs, and their walking speed. They stop close enough
-- for both pairs of hands to reach the suit (further for two big bellies: COACH_ROOM between the bodies).
local COACH_ROOM = 1.7
local COACH_START = 16
local COACH_MIN_START = 7
local COACH_STOP = 4
local WALK_SPEED = 4.5
-- The suit: how far ahead of whoever holds it, how high its middle is above their root, and how much it turns toward the camera.
local CARRY_AHEAD = 2
local KEEP_AHEAD = 1.5
local HOLD_UP = 0.1
local SUIT_TURN = math.rad(40)
local SUIT_SCALE = 0.9
local PRELOAD_SECONDS = 2
-- Where hands grip it, from its middle: up, out to each side (no further than the sleeves), and to the holder's side of its middle.
local GRIP_UP = 0.2
local GRIP_MOST_OUT = 1.2
local GRIP_DEPTH = 0.25
local REACH_SECONDS = 0.45
local LET_GO_SECONDS = 0.35
local HANDOVER_SECONDS = 0.5
-- The camera: from how far (it stops short of anything in the way), how far round from side-on toward the coach's back, its
-- lens and how low it looks. At the talk the player's back falls just past the answers' right edge and the width of the two
-- figures (the first in the dialogue's sizes, the second in screen heights), or as far right as this, leaving the left for
-- the talk screen. Before that the player is AIM_PLAYER of the way from the middle of the two to themself: in the middle of
-- the screen, with the coach coming in beside them.
local CAMERA_BACK = 13
local CAMERA_MIN_BACK = 5
local CAMERA_TURN = math.rad(15)
local CAMERA_LENS = 50
local CAMERA_DROP = 0.1
local ANSWERS_RIGHT_EDGE = 995
local FIGURES_WIDTH = 0.55
local PLAYER_MOST_ACROSS = 0.92
local AIM_PLAYER = 0.6
local DRIFT_CLOSER = 1.4 -- studs nearer by the handover
local TALK_MOVE_SECONDS = 1.6 -- the ease across to the talk's framing
-- Roblox's own R15 walk and stand. The arms forward are the bench shirt's, for a body with no hands to grip with.
local WALK_ANIMATION = "rbxassetid://507777826"
local STAND_ANIMATION = "rbxassetid://507766388"

local started = false

-- Loads and plays an animation on a body, or nil if it can't.
local function playOn(model: Model, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		local made = Instance.new("Animator")
		made.Parent = humanoid
		animator = made
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = MuscleMoveAnimations.swap(humanoid.Parent, id)
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Priority = priority
	track.Looped = true
	track:Play(0.2)
	return track
end

-- A copy of the suit to carry: its worn pieces in this look's colours, without the menus' stand-in body. Pivot in its middle.
local function suitCopy(look: ShopConfig.Item): Model?
	local previews = ReplicatedStorage:FindFirstChild(ShopRemotes.PREVIEWS_NAME)
	local template = previews and previews:FindFirstChild(look.model)
	if template == nil or not template:IsA("Model") then
		return nil
	end
	local copy = template:Clone()
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BasePart") then
			local key = string.match(part.Name, "_(%a+)$")
			if key == "StandIn" then
				part:Destroy()
			else
				local colour = key and look.colours[key]
				if colour then
					part.Color = colour
				end
			end
		end
	end
	local middle = copy:GetBoundingBox()
	copy.WorldPivot = middle
	copy:ScaleTo(SUIT_SCALE)
	-- Its meshes loaded before the scene needs them (a first use can take a moment), but the scene waits no more than a moment.
	local ready = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ copy })
		end)
		ready = true
	end)
	local deadline = os.clock() + PRELOAD_SECONDS
	while not ready and os.clock() < deadline do
		task.wait(0.05)
	end
	return copy
end

-- Who coaches this player ("Owner" or a lift), asked of the server.
local function activeCoach(): string
	local ok, view = pcall(function()
		return CoachingRemotes.waitForClient(ReplicatedStorage).get:InvokeServer()
	end)
	return if ok and typeof(view) == "table" and typeof(view.active) == "string" then view.active else CoachingConfig.OwnerId
end

-- Whether a coach has his clothes on and is on show: in a server's first half minute they are still being made, and his body is
-- kept out of sight until then (MuscleWearGate). A copy made that early stayed so: only his hands came in (Studio 2026-12-23).
local function isDressed(figure: Instance): boolean
	if figure:GetAttribute(ClothesConfig.BareAttribute) == true then
		return false
	end
	local old = figure:FindFirstChild(ClothesConfig.OldFolderName)
	for _, piece in ipairs(figure:GetDescendants()) do
		if piece:GetAttribute(ClothesConfig.HiddenWasAttribute) ~= nil and not (old and piece:IsDescendantOf(old)) then
			return false
		end
	end
	return true
end

-- The coach to copy, and whose he is: the player's own, waited for while he is being made and dressed (the game looks
-- normal meanwhile); after COACH_WAIT_SECONDS the Gym Owner if he is ready. Nil when neither figure ever came.
local function dressedCoach(id: string): (Instance?, string)
	local began = os.clock()
	while true do
		local waited = os.clock() - began
		local figures = ReplicatedStorage:FindFirstChild(CoachingConfig.FiguresFolder)
		local own = figures and figures:FindFirstChild(id)
		local owner = figures and figures:FindFirstChild(CoachingConfig.OwnerId)
		if own and isDressed(own) then
			return own, id
		elseif waited > COACH_WAIT_SECONDS then
			if owner and isDressed(owner) then
				return owner, CoachingConfig.OwnerId
			elseif own == nil and owner == nil then
				return nil, CoachingConfig.OwnerId
			elseif waited > COACH_WAIT_MAX then
				error("no coach is dressed yet") -- (no scene is better than half a coach; the suit is saved, MY GEAR has its test)
			end
		end
		task.wait(0.1)
	end
end

-- A copy of the player's own coach in his own body and clothes, his name and his id (whose voice speaks); the plain meet
-- coach when his figure isn't there. No name tag and nothing in his hands. His hands are closed: he is carrying something.
local function coachCopy(wanted: string): (Model, string, string)
	local template, id = dressedCoach(wanted)
	if template == nil then
		local folder = ReplicatedStorage:WaitForChild(GearRemotes.COACH_FIGURE, 10)
		template = folder and folder:FindFirstChild("Coach")
	end
	if template == nil or not template:IsA("Model") then
		error("no coach figure")
	end
	local copy = template:Clone()
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BillboardGui") or part:IsA("ProximityPrompt") or part:IsA("BaseScript")
			or string.sub(part.Name, 1, 9) == "Clipboard" then
			part:Destroy()
		elseif part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	local lift = (QuestConfig.Coaches :: any)[id]
	return copy, if lift and lift.name then lift.name else CoachingConfig.Owner.title, id
end

-- A muscle body's own hand piece is a fist; its open hand is a shape of its own. Shows one or the other.
local function openHands(body: Model, open: boolean)
	local shapes = body:FindFirstChild("HandShapes") -- (HandShapeConfig.FolderName)
	for _, side in ipairs({ "Left", "Right" }) do
		local shape = shapes and shapes:FindFirstChild("Open_" .. side)
		local hand = body:FindFirstChild(side .. "Hand")
		if shape and shape:IsA("BasePart") and hand and hand:IsA("BasePart") then
			hand.Transparency = if open then 1 else 0
			shape.Transparency = if open then 0 else 1
		end
	end
end

-- Half a body's depth, front to back, at its chest and belly.
local function halfDepth(body: Model): number
	local deepest = 0
	for _, name in ipairs({ "UpperTorso", "LowerTorso" }) do
		local part = body:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			deepest = math.max(deepest, part.Size.Z)
		end
	end
	return deepest / 2
end

-- An arm that reaches for `target`, not at all until its Weight goes up. Nil on a body without hands.
local function armFor(body: Model, side: string, target: Attachment): IKControl?
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local upper = body:FindFirstChild(side .. "UpperArm")
	local hand = body:FindFirstChild(side .. "Hand")
	if humanoid == nil or upper == nil or hand == nil then
		return nil
	end
	local arm = Instance.new("IKControl")
	arm.Name = "SuitCutsceneGrip_" .. side
	arm.Type = Enum.IKControlType.Position
	arm.ChainRoot = upper
	arm.EndEffector = hand
	arm.Target = target
	arm.Weight = 0
	arm.Parent = humanoid
	return arm
end

local function setArms(arms: { IKControl }, weight: number, seconds: number)
	for _, arm in ipairs(arms) do
		if seconds <= 0 then
			arm.Weight = weight
		else
			TweenService:Create(arm, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Weight = weight }):Play()
		end
	end
end

-- Where the camera stands from the middle of the scene: side-on with the coach on the left and the player on the right, then
-- turned toward the coach's back, so the suit's front faces it. `way` points from the player to the coach.
local function cameraDirection(way: Vector3): Vector3
	return -way:Cross(Vector3.yAxis).Unit * math.cos(CAMERA_TURN) + way * math.sin(CAMERA_TURN)
end

function SuitCutscene.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = GearRemotes.waitForClient(ReplicatedStorage)
	local playerGui = player:WaitForChild("PlayerGui")

	local bigSound = Instance.new("Sound")
	bigSound.SoundId = GearStatsConfig.Sounds.Big
	bigSound.Volume = 0.8
	bigSound.Parent = playerGui

	remotes.suitTestPassed.OnClientEvent:Connect(function()
		bigSound:Play()
	end)

	-- How far it is clear from a point along a flat direction, at head height, up to `reach`.
	local function roomFrom(from: Vector3, direction: Vector3, reach: number, character: Model): number
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local hit = workspace:Raycast(from + Vector3.new(0, 1.5, 0), direction * reach, params)
		return if hit then hit.Distance else reach
	end

	-- Which way the coach walks in from: the one with the most floor for the walk and for the camera, up to COACH_START.
	local function clearWay(root: BasePart, character: Model): (Vector3, number)
		local looks = root.CFrame
		local best, bestRoom, bestScore = Vector3.new(looks.LookVector.X, 0, looks.LookVector.Z).Unit, 0, -1
		for _, way in ipairs({ looks.LookVector, looks.RightVector, -looks.RightVector, -looks.LookVector }) do
			local flat = Vector3.new(way.X, 0, way.Z).Unit
			local room = roomFrom(root.Position, flat, COACH_START + 3, character) - 2
			local cameraRoom = roomFrom(root.Position + flat * (COACH_STOP / 2), cameraDirection(flat), CAMERA_BACK + 2, character)
			local score = math.min(room, COACH_START) + math.min(cameraRoom, CAMERA_BACK) * 2
			if score > bestScore then
				best, bestRoom, bestScore = flat, room, score
			end
		end
		return best, math.clamp(bestRoom, COACH_MIN_START, COACH_START)
	end

	-- ------------------------------------------------------------ the scene
	local function scene(news: GearRemotes.SuitCutsceneNews, look: ShopConfig.Item, character: Model, root: BasePart,
		cleanup: { () -> () }, hidden: { ScreenGui })
		local camera = workspace.CurrentCamera
		-- Made first, while the game still looks normal: it can take a moment to load.
		local suit = suitCopy(look)
		local coach, coachName, coachId = coachCopy(activeCoach())
		-- (and the player's own body, for the same reason: just spawned or just grown, it is out of sight for a moment)
		local dressedBy = os.clock() + COACH_WAIT_SECONDS
		while not isDressed(character) and character.Parent and os.clock() < dressedBy do
			task.wait(0.1)
		end
		CoachVoice.preload(coachId)

		-- Everything off the screen, all at once.
		for _, other in ipairs(playerGui:GetChildren()) do
			if other:IsA("ScreenGui") and other.Enabled and string.sub(other.Name, 1, 13) ~= "CoachDialogue" then
				other.Enabled = false
				table.insert(hidden, other)
			end
		end

		-- Held still, on this screen only, facing the way the coach comes from.
		local wasAnchored = root.Anchored
		root.Anchored = true
		table.insert(cleanup, function()
			if root.Parent then
				root.Anchored = wasAnchored
			end
		end)
		local way, startDistance = clearWay(root, character)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
		local playerAt = root.CFrame
		local stopAt = math.max(COACH_STOP, halfDepth(character) + halfDepth(coach) + COACH_ROOM)

		-- The coach, a long way off, on the player's floor whatever size the player is.
		table.insert(cleanup, function()
			coach:Destroy()
		end)
		local playerBody = character:FindFirstChildOfClass("Humanoid")
		local coachBody = coach:FindFirstChildOfClass("Humanoid")
		local coachRoot = coach:FindFirstChild("HumanoidRootPart")
		local coachHeight = playerAt.Position.Y
		if playerBody and coachBody and coachRoot and coachRoot:IsA("BasePart") then
			local floor = playerAt.Position.Y - playerBody.HipHeight - root.Size.Y / 2
			coachHeight = floor + coachBody.HipHeight + coachRoot.Size.Y / 2
		end
		local function coachAt(distance: number): CFrame
			local spot = playerAt.Position + way * distance
			spot = Vector3.new(spot.X, coachHeight, spot.Z)
			return CFrame.lookAt(spot, Vector3.new(playerAt.Position.X, coachHeight, playerAt.Position.Z))
		end
		coach:PivotTo(coachAt(startDistance))
		coach.Parent = workspace
		local walking = playOn(coach, WALK_ANIMATION, Enum.AnimationPriority.Movement)

		-- The suit in the coach's hands, its front turned toward the camera.
		local toCamera = cameraDirection(way)
		local front = (way * math.cos(SUIT_TURN) + -way:Cross(Vector3.yAxis).Unit * math.sin(SUIT_TURN)).Unit
		local function suitWith(holder: CFrame, ahead: number): CFrame
			local at = holder.Position + holder.LookVector * ahead + Vector3.new(0, HOLD_UP, 0)
			return CFrame.lookAt(at, at + front)
		end
		local coachArms: { IKControl } = {}
		local playerArms: { IKControl } = {}
		if suit then
			local made = suit
			made:PivotTo(suitWith(coachAt(startDistance), CARRY_AHEAD))
			made.Parent = workspace
			table.insert(cleanup, function()
				made:Destroy()
			end)
			local _, size = made:GetBoundingBox()
			local out = math.min(size.X / 2, GRIP_MOST_OUT)
			local base = made:FindFirstChildWhichIsA("BasePart", true)
			-- The suit's front is its -Z, the side toward the coach. Its +X is on the player's right and the coach's left.
			local function grip(name: string, x: number, z: number): Attachment
				local point = Instance.new("Attachment")
				point.Name = name
				point.Parent = base
				point.WorldCFrame = made:GetPivot() * CFrame.new(x, GRIP_UP, z)
				return point
			end
			for _, hold in ipairs({
				{ body = coach, side = "Left", x = out, z = -GRIP_DEPTH, into = coachArms },
				{ body = coach, side = "Right", x = -out, z = -GRIP_DEPTH, into = coachArms },
				{ body = character, side = "Right", x = out, z = GRIP_DEPTH, into = playerArms },
				{ body = character, side = "Left", x = -out, z = GRIP_DEPTH, into = playerArms },
			}) do
				local arm = armFor(hold.body, hold.side, grip(hold.side .. "Grip", hold.x, hold.z))
				if arm then
					table.insert(hold.into, arm)
					local made2 = arm
					table.insert(cleanup, function()
						made2:Destroy()
					end)
				end
			end
			setArms(coachArms, 1, 0)
		end

		-- The camera, from the moment the UI goes (CinemaSmoother eases it over from the player's own view). The lens is put
		-- back after.
		local oldLens = camera.FieldOfView
		local oldType = camera.CameraType
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_LENS
		table.insert(cleanup, function()
			camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
			camera.FieldOfView = oldLens
		end)
		local middle = playerAt.Position + way * (stopAt / 2)
		local room = roomFrom(middle, toCamera, CAMERA_BACK + 1, character) - 1
		local eye = middle + toCamera * math.clamp(room, CAMERA_MIN_BACK, CAMERA_BACK) + Vector3.new(0, 1, 0)
		-- Turned left of the player's back by just enough to put it there on this screen's shape.
		local backOfPlayer = playerAt.Position - way * 1.2 - eye
		local halfWidth = math.tan(math.rad(CAMERA_LENS / 2)) * camera.ViewportSize.X / camera.ViewportSize.Y
		local screen = camera.ViewportSize
		local across = math.min(PLAYER_MOST_ACROSS, (ANSWERS_RIGHT_EDGE * UIStyle.screenScale() + FIGURES_WIDTH * screen.Y) / screen.X)
		local turnLeft = math.atan((2 * across - 1) * halfWidth)
		local looking = CFrame.fromAxisAngle(Vector3.yAxis, turnLeft):VectorToWorldSpace(Vector3.new(backOfPlayer.X, 0, backOfPlayer.Z).Unit)
		local talkShot = CFrame.lookAt(eye, eye + looking - Vector3.new(0, CAMERA_DROP, 0))
		local aim = middle:Lerp(playerAt.Position, AIM_PLAYER)
		local openShot = CFrame.lookAt(eye, Vector3.new(aim.X, eye.Y - 0.9, aim.Z))
		local sceneFrom = os.clock()
		local walkSeconds = (startDistance - stopAt) / WALK_SPEED
		local talkFrom: number? = nil
		local function eased(u: number): number
			u = math.clamp(u, 0, 1)
			return u * u * u * (u * (u * 6 - 15) + 10)
		end
		-- (a render step of its own, before CinemaSmoother's: set after it, its gentle way in is written over)
		RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 2, function()
			local near = openShot + openShot.LookVector * (DRIFT_CLOSER * eased((os.clock() - sceneFrom) / (walkSeconds + 2)))
			camera.CFrame = if talkFrom then near:Lerp(talkShot, eased((os.clock() - talkFrom) / TALK_MOVE_SECONDS)) else near
		end)
		table.insert(cleanup, function()
			RunService:UnbindFromRenderStep(CAMERA_NAME)
		end)

		-- The walk.
		local walkFrom = os.clock()
		while true do
			local u = math.min(1, (os.clock() - walkFrom) / walkSeconds)
			local at = coachAt(startDistance + (stopAt - startDistance) * u)
			coach:PivotTo(at)
			if suit then
				suit:PivotTo(suitWith(at, CARRY_AHEAD))
			end
			if u >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		if walking then
			walking:Stop(0.25)
		end
		local standing = playOn(coach, STAND_ANIMATION, Enum.AnimationPriority.Idle)
		if standing then
			standing:Play(0.25)
		end
		task.wait(0.35)

		-- The handover: the player's hands come up and take hold, then the coach's let go and it comes in to the player.
		if #playerArms > 0 then
			setArms(playerArms, 1, REACH_SECONDS)
		else
			local raised = playOn(character, WornGearConfig.BenchShirtArmsAnimation, Enum.AnimationPriority.Action)
			if raised then
				local arms = raised
				table.insert(cleanup, function()
					arms:Stop(0.3)
				end)
			end
		end
		task.wait(REACH_SECONDS + 0.15)
		bigSound:Play()
		setArms(coachArms, 0, LET_GO_SECONDS)
		if suit then
			local from, to = suit:GetPivot(), suitWith(playerAt, KEEP_AHEAD)
			local began = os.clock()
			while true do
				local u = math.min(1, (os.clock() - began) / HANDOVER_SECONDS)
				suit:PivotTo(from:Lerp(to, u * u * (3 - 2 * u)))
				if u >= 1 then
					break
				end
				RunService.RenderStepped:Wait()
			end
		end
		task.wait(0.35)

		-- The talk: the camera makes room for it on the left, then the coach's own talk screen opens, on a copy of him as he
		-- stands there.
		openHands(coach, true)
		talkFrom = os.clock()
		task.wait(TALK_MOVE_SECONDS)
		local converse = CoachDialogue.converse
		if converse == nil then
			return
		end
		converse(coach, coachName, function(say, ask)
			-- A line in his voice while its words type out; returns when both are done, so no line is ever cut off.
			local function speak(key: string, text: string)
				local seconds = CoachVoice.seconds(coachId, key)
				local began = os.clock()
				if seconds then
					CoachVoice.say(coachId, key)
				end
				say(text, seconds ~= nil)
				if seconds then
					task.wait(math.max(0, seconds - (os.clock() - began)))
				end
			end
			speak(KEY_ONE, LINE_ONE)
			task.wait(PAUSE_AFTER_LINE)
			speak(KEY_TWO, LINE_TWO)
			task.wait(PAUSE_BEFORE_ANSWERS)
			-- Until they answer. A test the server refuses leaves the answers up, with its reason.
			while ask({ { text = "Let's do it.", value = "Test" }, { text = "Not yet.", value = "Later" } }) == "Test" do
				local ok, done, message = pcall(function()
					return remotes.startTest:InvokeServer(news.pieceId)
				end)
				if ok and done then
					break
				end
				say(if ok and typeof(message) == "string" then message else "That didn't go through. Try again.")
			end
		end)
	end

	local playing = false
	local function play(news: GearRemotes.SuitCutsceneNews)
		local suit = GearStats.suit(news.suitId)
		local look = suit and ShopConfig.find(suit.look)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if playing or look == nil or character == nil or root == nil or not root:IsA("BasePart") then
			return
		end
		playing = true
		MenuKeys.setScene("Suit", true) -- (no menu opens over the scene: Daily Rewards did, Studio 2026-12-23)
		local cleanup: { () -> () } = {}
		local hidden: { ScreenGui } = {}
		local ok, problem = pcall(scene, news, look, character, root, cleanup, hidden)
		if not ok then
			warn("[SuitCutscene] " .. tostring(problem))
		end
		-- Whatever happened, everything comes back.
		for index = #cleanup, 1, -1 do
			pcall(cleanup[index])
		end
		for _, other in ipairs(hidden) do
			if other.Parent then
				other.Enabled = true
			end
		end
		MenuKeys.setScene("Suit", false)
		playing = false
	end

	remotes.suitCutscene.OnClientEvent:Connect(function(news: GearRemotes.SuitCutsceneNews)
		if typeof(news) == "table" and typeof(news.suitId) == "string" and typeof(news.pieceId) == "string" then
			task.spawn(play, news)
		end
	end)
end

return SuitCutscene
